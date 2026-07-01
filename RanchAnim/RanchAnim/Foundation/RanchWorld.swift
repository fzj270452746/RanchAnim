//
//  RanchWorld.swift
//  Foundation (聚合根)
//
//  牧场世界 —— 整个对象树的根。它替代了被需求明令禁止的 GameManager / .shared 单例：
//  改为一个由 SceneDelegate 持有、向下注入的领域聚合体。
//
//  职责：
//  - 组装所有域 store（TileRiver / PastureBoard / Treasury / TaskLedger / ClimateField）
//    与 ECS 系统（Feeding / Mood / Production / Discovery）与时钟（RanchClock）。
//  - 每帧 tick：推进牌生成、进食、情绪、生产、发现，并把产出自动售卖。
//  - 监听领域事件，转发给任务台账。
//  - 处理游戏进程解锁（按天）、离线收益结算、存档读写。
//
//  注意：世界自身不直接触碰 UI。UI（场景/部件）订阅 EventBus 或读取 store 快照。
//

import Foundation
import QuartzCore

final class RanchWorld {

    // 基础设施
    let bus = EventBus()
    let clock: RanchClock

    // 域 store
    let river: TileRiver
    let pasture: PastureBoard
    let treasury: Treasury
    let ledger: TaskLedger
    let climate: ClimateField
    let conduit: TileConduit
    let mastery: MasteryLedger

    // ECS 系统（无状态，按帧调用）
    private let feeding = FeedingPipeline()
    private let mood = MoodEngine()
    private let production = ProductionLoop()
    private let discovery = DiscoveryEngine()
    private let router = FlowRouter()

    // 进程：已按天解锁过的物种，避免重复解锁。
    private var dayUnlockGranted: Set<SpeciesKind> = []

    // 事件订阅凭证
    private var tokens: [EventToken] = []

    /// 最近一次产出是否命中喜好（按 habitatID 暂存，喂养→生产之间传递）。
    private var preferredFlags: [UUID: Bool] = [:]

    // 离线结算上限（需求：最长 8 小时）。
    static let maxOfflineSeconds: TimeInterval = 8 * 3600

    private var lastSeen: Date

    // MARK: - 组装

    private init(snapshot: RanchSnapshot) {
        self.clock = RanchClock(elapsed: snapshot.clockElapsed, dayCount: snapshot.dayCount, bus: bus)
        self.river = TileRiver(tray: snapshot.tray, bus: bus)
        self.treasury = Treasury(coins: snapshot.coins, gems: snapshot.gems,
                                 lifetimeCoins: snapshot.lifetimeCoins, bus: bus)
        self.climate = ClimateField(current: snapshot.weather, bus: bus)
        self.ledger = TaskLedger(tasks: snapshot.tasks, issuedOnDay: snapshot.tasksIssuedOnDay, bus: bus)
        let installedModules = Set((snapshot.conduitModules ?? []).compactMap { ConduitModule(rawValue: $0) })
        self.conduit = TileConduit(installed: installedModules,
                                   isActive: snapshot.conduitActive ?? false,
                                   bus: bus)
        self.lastSeen = snapshot.lastSeen

        // 重建牧栏实体。
        let entities: [CreatureEntity] = snapshot.habitats.map { snap in
            let e = CreatureEntity(species: snap.species, id: snap.id)
            e.moodState.satisfaction = snap.satisfaction
            e.production.lifetimeYields = snap.lifetimeYields
            e.lane = snap.lane
            return e
        }
        // 还原图鉴。
        var codex: [SpeciesKind: Date] = [:]
        for (raw, date) in snapshot.codexEntries {
            if let kind = SpeciesKind(rawValue: raw) { codex[kind] = date }
        }
        let regions = Set(snapshot.unlockedRegions)
        self.pasture = PastureBoard(habitats: entities, unlockedRegions: regions,
                                    codexEntries: codex, bus: bus)

        // 还原收集大师里程碑。
        let grantedTiers = Set((snapshot.masteryTiers ?? []).compactMap { MasteryTier(rawValue: $0) })
        self.mastery = MasteryLedger(grantedTiers: grantedTiers)
        // 老存档/新开局可能已含初始物种：静默对账，把已达成档位记为已授予，
        // 避免回归即被里程碑弹窗轰炸。后续新发现才会正常触发奖励。
        if snapshot.masteryTiers == nil {
            mastery.reconcileSilently(progress: pasture.codexProgress)
        }

        wireEvents()
    }

    /// 启动：读取存档或新开局。
    static func bootstrap() -> RanchWorld {
        let snapshot = SaveArchive.load() ?? RanchSnapshot.newGame()
        return RanchWorld(snapshot: snapshot)
    }

    // MARK: - 事件接线（把领域事件转发给任务台账等）

    private func wireEvents() {
        tokens.append(bus.observe(TileConsumedEvent.self) { [weak self] ev in
            self?.ledger.recordFeed()
            self?.preferredFlags[ev.habitatID] = ev.wasPreferred
        })
        tokens.append(bus.observe(HarvestYieldedEvent.self) { [weak self] ev in
            guard let self = self else { return }
            // 产出即自动售卖。
            self.treasury.sell(ev.resource, amount: ev.amount)
            self.ledger.recordProduce(ev.resource, amount: ev.amount)
        })
        tokens.append(bus.observe(CoinBalanceChangedEvent.self) { [weak self] _ in
            // 任务“赚取金币”用增量统计，这里在 sell 时已通过 lifetime 处理，留空避免重复。
            _ = self
        })
        tokens.append(bus.observe(AnimalHappyEvent.self) { [weak self] _ in
            self?.ledger.recordHappy()
        })
        tokens.append(bus.observe(NewRanchDayEvent.self) { [weak self] ev in
            self?.handleNewDay(ev.dayCount)
        })
        // 每当图鉴新增一个物种，评估是否跨过收集里程碑。
        tokens.append(bus.observe(CreatureDiscoveredEvent.self) { [weak self] _ in
            self?.evaluateMastery()
        })
    }

    // MARK: - 收集大师里程碑评估

    /// 检查当前图鉴完成度是否跨过新的里程碑；若有则发奖励并广播庆祝事件。
    private func evaluateMastery() {
        let progress = pasture.codexProgress
        let unlocked = mastery.newlyUnlocked(progress: progress)
        guard !unlocked.isEmpty else { return }
        mastery.markGranted(unlocked)
        let discovered = pasture.codexEntries.count
        let total = SpeciesCodex.total
        // 逐档发奖励 + 广播（通常一次只跨一档，但循环以防一次解锁多只）。
        for tier in unlocked {
            treasury.creditCoins(tier.reward.coins)
            treasury.creditGems(tier.reward.gems)
            bus.emit(CodexMilestoneReachedEvent(tier: tier, discovered: discovered, total: total))
        }
    }

    // MARK: - 每帧推进

    /// 由场景的 update(_:) 调用，dt 为真实秒。
    func tick(realDelta dt: TimeInterval) {
        // 真实秒即游戏内秒（节奏已在 RanchClock.secondsPerDay 内压缩）。
        let gameDelta = dt

        // 1) 时钟推进（可能触发新一天/昼夜）。
        clock.advance(by: gameDelta)
        let night = clock.isNight
        let weather = climate.current

        // 2) 牌生成。
        river.advance(by: gameDelta, weather: weather)

        // 2.5) 自动布线投喂（传送带/分流器/合流器）。把牌盘的牌按择优规则送给动物。
        router.step(conduit: conduit, river: river, habitats: pasture.habitats,
                    isNight: night, dt: gameDelta, bus: bus)

        // 3) 逐个动物：进食 → 生产 → 情绪。
        for entity in pasture.habitats {
            let meal = feeding.step(entity, dt: gameDelta, weather: weather, isNight: night, bus: bus)
            let preferred = meal.preferred || (preferredFlags[entity.id] ?? false)
            _ = production.step(entity, dt: gameDelta,
                                recentlyPreferred: preferred,
                                weather: weather, isNight: night, bus: bus) {
                Double.random(in: 0...1) < (0.25 + weather.gemBonusChance)
            }
            preferredFlags[entity.id] = false
            mood.step(entity, dt: gameDelta, isNight: night, bus: bus)
        }

        // 4) 稀有发现。
        if let found = discovery.attempt(dt: gameDelta, weather: weather,
                                         unlockedRegions: pasture.unlockedRegions,
                                         alreadyHave: pasture.ownedSpecies,
                                         bus: bus) {
            pasture.raiseHabitat(for: found)
        }
    }

    // MARK: - 投喂（玩家操作入口）

    /// 把牌盘中第 index 张牌投放到指定牧栏。返回是否成功。
    @discardableResult
    func dropTrayTile(at index: Int, into habitatID: UUID) -> Bool {
        guard let entity = pasture.habitats.first(where: { $0.id == habitatID }),
              let tile = river.take(at: index) else { return false }
        entity.lane.append(tile)
        return true
    }

    /// 直接把一张指定的牌投入牧栏（用于拖拽已知牌对象）。
    @discardableResult
    func dropTile(_ tile: MahjongTile, into habitatID: UUID, fromTrayIndex index: Int) -> Bool {
        guard let entity = pasture.habitats.first(where: { $0.id == habitatID }) else { return false }
        guard river.take(at: index) != nil else { return false }
        entity.lane.append(tile)
        return true
    }

    // MARK: - 建造 / 解锁（玩家操作入口）

    /// 尝试购买并建造某物种。返回失败原因（nil 表示成功）。
    func purchaseHabitat(_ kind: SpeciesKind) -> PurchaseFailure? {
        let profile = SpeciesCodex.profile(kind)
        // 区域需先解锁。
        guard pasture.isRegionUnlocked(profile.region) else { return .regionLocked(profile.region) }
        // 解锁规则。
        switch profile.unlock {
        case .fromStart:
            break
        case .onDay(let d):
            guard clock.dayCount >= d else { return .lockedUntilDay(d) }
        case .purchase(let coins):
            guard treasury.spendCoins(coins) else { return .notEnoughCoins(coins) }
        case .purchaseGems(let gems):
            guard treasury.spendGems(gems) else { return .notEnoughGems(gems) }
        case .discovery:
            // 发现型不可在商店购买。
            return .undiscoverable
        }
        pasture.raiseHabitat(for: kind)
        return nil
    }

    /// 尝试解锁一个区域。
    func unlockRegion(_ region: RanchRegion) -> Bool {
        guard !pasture.isRegionUnlocked(region) else { return true }
        guard treasury.spendCoins(region.unlockCost) else { return false }
        pasture.unlock(region: region)
        return true
    }

    /// 领取任务奖励。
    func claimTask(_ taskID: String) {
        guard let reward = ledger.claim(taskID: taskID) else { return }
        treasury.creditCoins(reward.coins)
        treasury.creditGems(reward.gems)
    }

    // MARK: - 进程：新的一天

    private func handleNewDay(_ day: Int) {
        // 天气每日刷新。
        climate.rollDailyWeather()
        // 任务每日刷新。
        ledger.refresh(forDay: day)
        // 进程解锁：Day 3 免费授予传送带（需求第十四节）。
        grantScheduledConduits(forDay: day)
    }

    /// 按进程天数免费授予到期的物流模块（目前仅传送带 Day 3）。
    private func grantScheduledConduits(forDay day: Int) {
        for module in ConduitModule.allCases {
            guard case .grantedOnDay(let d) = module.cost, day >= d else { continue }
            if !conduit.has(module) { conduit.install(module) }
        }
    }

    // MARK: - 物流（玩家操作入口）

    /// 安装一个物流模块。返回失败原因（nil 表示成功）。
    func installConduit(_ module: ConduitModule) -> PurchaseFailure? {
        guard !conduit.has(module) else { return nil }
        switch module.cost {
        case .grantedOnDay(let d):
            guard clock.dayCount >= d else { return .lockedUntilDay(d) }
            conduit.install(module)
        case .coins(let c):
            guard treasury.spendCoins(c) else { return .notEnoughCoins(c) }
            conduit.install(module)
        }
        return nil
    }

    /// 切换自动投喂开关。
    func toggleConduit(_ on: Bool) {
        conduit.setActive(on)
    }

    // MARK: - 离线收益结算

    /// 回归玩家结算：按离线时长估算被动产出并入账金币。
    func settleReturningKeeper() {
        let now = Date()
        let gap = min(RanchWorld.maxOfflineSeconds, max(0, now.timeIntervalSince(lastSeen)))
        lastSeen = now
        guard gap > 60 else { return }   // 不足 1 分钟不结算

        // 估算每秒被动金币产出：对每个动物按 期望产量/间隔 × 单价 × 平均情绪(0.8) 估值。
        var coinsPerSecond = 0.0
        for entity in pasture.habitats {
            let p = entity.profile
            guard !p.produces.isPremiumCurrency else { continue }
            let perSec = Double(p.yieldAmount) / p.baseInterval
            coinsPerSecond += perSec * Double(p.produces.unitPrice) * 0.8
        }
        // 离线效率打折（需求 Income = Production × Efficiency × Time）。
        let efficiency = 0.5
        let earned = Int(coinsPerSecond * gap * efficiency)
        if earned > 0 {
            treasury.creditCoins(earned)
            bus.emit(OfflineSettledEvent(coins: earned, seconds: gap))
        }
    }

    // MARK: - 存档

    func snapshot() -> RanchSnapshot {
        var codexRaw: [String: Date] = [:]
        for (kind, date) in pasture.codexEntries { codexRaw[kind.rawValue] = date }
        return RanchSnapshot(
            schemaVersion: 1,
            clockElapsed: clock.elapsed,
            dayCount: clock.dayCount,
            lastSeen: Date(),
            coins: treasury.coins,
            gems: treasury.gems,
            lifetimeCoins: treasury.lifetimeCoins,
            weather: climate.current,
            tray: river.tray,
            habitats: pasture.habitats.map {
                HabitatSnapshot(id: $0.id, species: $0.species,
                                satisfaction: $0.moodState.satisfaction,
                                lifetimeYields: $0.production.lifetimeYields,
                                lane: $0.lane)
            },
            unlockedRegions: Array(pasture.unlockedRegions),
            codexEntries: codexRaw,
            tasks: ledger.tasks,
            tasksIssuedOnDay: ledger.issuedOnDay,
            conduitModules: conduit.installed.map { $0.rawValue },
            conduitActive: conduit.isActive,
            masteryTiers: mastery.grantedTiers.map { $0.rawValue }
        )
    }

    func persist() {
        lastSeen = Date()
        SaveArchive.save(snapshot())
    }
}

/// 购买失败原因。
enum PurchaseFailure {
    case regionLocked(RanchRegion)
    case lockedUntilDay(Int)
    case notEnoughCoins(Int)
    case notEnoughGems(Int)
    case undiscoverable

    var message: String {
        switch self {
        case .regionLocked(let r):   return "Unlock \(r.title) first"
        case .lockedUntilDay(let d): return "Unlocks on Day \(d)"
        case .notEnoughCoins(let c): return "Need 🪙 \(c)"
        case .notEnoughGems(let g):  return "Need 💎 \(g)"
        case .undiscoverable:        return "Found only in the wild"
        }
    }
}

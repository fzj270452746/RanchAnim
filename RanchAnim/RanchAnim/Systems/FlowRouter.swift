//
//  FlowRouter.swift
//  Systems (ECS)
//
//  牌流路由系统。需求第六节核心差异化玩法的“大脑”：当玩家装上传送带后，
//  本系统按节拍把牌盘里的牌自动投送给“最该吃到它”的动物——免去逐张手拖，
//  把乐趣从“操作”转移到“布局与优化”。
//
//  设计要点（贴合休闲/中老年/Mahjong 用户）：
//  - 一次只走一张牌、带可见节拍，玩家能看清牌在流动；
//  - 评分择优：优先喂“正缺这张喜好牌”的动物，让产量与情绪自然最优；
//  - Splitter 分流器：一个节拍内可并行投送多只动物，吞吐翻倍；
//  - Merger 合流器：把“能续上组合”的牌定向送给连张/顺子/同花色连吃的高级动物；
//  - 不抢手动：玩家仍可随时手拖；路由只搬运“没人管”的牌，且不塞爆通道。
//
//  纯系统：不持有状态，所有状态来自 TileConduit / TileRiver / CreatureEntity。
//

import Foundation

struct FlowRouter {

    /// 自动投送节拍：每多少游戏内秒尝试投送一次（让流动可见、不瞬移）。
    private let dispatchInterval: TimeInterval = 0.55
    /// 单个动物喂养通道允许排队的最大牌数（避免无脑灌满）。
    private let laneSoftCap = 4

    /// 推进一次自动路由。返回本次实际投送的（牌盘下标→动物）数量。
    /// river/conduit/habitats 均为引用，直接就地变更。
    @discardableResult
    func step(conduit: TileConduit,
              river: TileRiver,
              habitats: [CreatureEntity],
              isNight: Bool,
              dt: TimeInterval,
              bus: EventBus) -> Int {

        // 未运转 / 夜晚（动物睡觉）/ 无牌 / 无动物：不投送。
        guard conduit.isRunning, !isNight,
              !river.tray.isEmpty, !habitats.isEmpty else {
            conduit.dispatchCooldown = 0
            return 0
        }

        conduit.dispatchCooldown -= dt
        guard conduit.dispatchCooldown <= 0 else { return 0 }
        conduit.dispatchCooldown = dispatchInterval

        // 本节拍可投送的目标数（分流器决定）。
        let budget = conduit.dispatchBudget
        var dispatched = 0
        var usedHabitats = Set<UUID>()

        for _ in 0..<budget {
            guard !river.tray.isEmpty else { break }
            guard let plan = bestAssignment(tray: river.tray,
                                            habitats: habitats,
                                            mergerOn: conduit.mergerEnabled,
                                            exclude: usedHabitats) else { break }

            // 执行投送：从牌盘取出该牌，进入目标动物通道。
            guard let tile = river.take(at: plan.trayIndex) else { break }
            if let entity = habitats.first(where: { $0.id == plan.habitatID }) {
                entity.lane.append(tile)
                usedHabitats.insert(entity.id)
                dispatched += 1
                bus.emit(TileRoutedEvent(habitatID: entity.id, tile: tile, preferredBound: plan.score >= 2))
            }
        }
        return dispatched
    }

    // MARK: - 评分择优

    /// 一次投送方案。
    private struct Assignment {
        let trayIndex: Int
        let habitatID: UUID
        let score: Int
    }

    /// 在所有(牌, 动物)配对里挑最优。score 越高越该投。
    private func bestAssignment(tray: [MahjongTile],
                                habitats: [CreatureEntity],
                                mergerOn: Bool,
                                exclude: Set<UUID>) -> Assignment? {
        var best: Assignment?

        for (ti, tile) in tray.enumerated() {
            for entity in habitats {
                if exclude.contains(entity.id) { continue }
                // 通道太满就别再塞。
                if entity.lane.count >= laneSoftCap { continue }

                let score = score(tile: tile, for: entity, mergerOn: mergerOn)
                if score <= 0 { continue }
                if best == nil || score > best!.score {
                    best = Assignment(trayIndex: ti, habitatID: entity.id, score: score)
                }
            }
        }
        return best
    }

    /// 给“把 tile 投给 entity”打分。
    /// 3=完成/续上组合，2=命中单花色喜好，1=兔子等任意牌可吃，0=不该投。
    private func score(tile: MahjongTile, for entity: CreatureEntity, mergerOn: Bool) -> Int {
        switch entity.appetiteState.appetite {

        case .anything:
            // 兜底可吃，但优先级最低（让喜好动物先拿）。
            return 1

        case .suit(let s):
            return tile.suit == s ? 2 : 0

        case .identicalRun(let n):
            guard mergerOn else { return tile == entity.lane.last ? 1 : 0 }
            return combosIdentical(tile: tile, lane: entity.lane, need: n) ? 3 : 0

        case .suitStreak(let s, let n):
            guard tile.suit == s else { return 0 }
            guard mergerOn else { return 1 }
            return combosSuitStreak(tile: tile, suit: s, lane: entity.lane, need: n) ? 3 : 1

        case .sequence(let len):
            guard mergerOn else { return continuesSequence(tile: tile, lane: entity.lane) ? 1 : 0 }
            return continuesSequence(tile: tile, lane: entity.lane, target: len) ? 3 : 0

        case .suitCombo(let a, let b):
            guard tile.suit == a || tile.suit == b else { return 0 }
            guard mergerOn else { return 1 }
            // 通道里已经有“另一种花色”，这张能凑成组合 → 高分。
            let lanesuits = Set(entity.lane.map { $0.suit })
            let other: TileSuit = (tile.suit == a) ? b : a
            return lanesuits.contains(other) ? 3 : 1
        }
    }

    // MARK: - 组合续接判定（仅看“即将排队”的牌是否能续上）

    /// 把这张牌排进通道后，末尾是否凑齐 need 张完全相同的牌。
    private func combosIdentical(tile: MahjongTile, lane: [MahjongTile], need: Int) -> Bool {
        var tail = lane.suffix(need - 1).filter { $0 == tile }.count
        // 仅当通道末尾连续相同才算续接。
        tail = trailingMatch(lane: lane) { $0 == tile }
        return tail + 1 >= need
    }

    /// 把这张牌排进通道后，末尾是否凑齐 need 张同花色。
    private func combosSuitStreak(tile: MahjongTile, suit: TileSuit, lane: [MahjongTile], need: Int) -> Bool {
        let tail = trailingMatch(lane: lane) { $0.suit == suit }
        return tail + 1 >= need
    }

    /// 通道末尾是否能让这张牌续上同花色递增顺子。
    private func continuesSequence(tile: MahjongTile, lane: [MahjongTile], target: Int = 3) -> Bool {
        guard let last = lane.last else { return true } // 空通道：作为顺子起点
        return tile.suit == last.suit && tile.rank == last.rank + 1
    }

    /// 计算通道末尾连续满足条件的牌数。
    private func trailingMatch(lane: [MahjongTile], _ predicate: (MahjongTile) -> Bool) -> Int {
        var count = 0
        for tile in lane.reversed() {
            if predicate(tile) { count += 1 } else { break }
        }
        return count
    }
}

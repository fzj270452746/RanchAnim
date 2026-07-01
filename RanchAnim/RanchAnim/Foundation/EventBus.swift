//
//  EventBus.swift
//  Foundation
//
//  事件驱动通信枢纽。需求明确要求通过 NotificationCenter / Combine 发布事件，
//  并以 TileConsumedEvent / AnimalHappyEvent / RareAnimalUnlockedEvent 这类领域事件命名。
//
//  做法：每个事件是一个独立的强类型 struct，遵循 RanchEvent；
//  EventBus 是对 NotificationCenter 的薄封装，提供类型安全的 emit / observe。
//  它不是单例 —— 由 RanchWorld 持有并向下注入。
//

import Foundation

/// 所有牧场领域事件的标记协议。每个事件自带唯一通知名。
protocol RanchEvent {
    static var channel: Notification.Name { get }
}

extension RanchEvent {
    static var channel: Notification.Name {
        Notification.Name("ranch.event.\(String(describing: Self.self))")
    }
}

/// 类型安全的事件总线，封装一个私有 NotificationCenter。
final class EventBus {

    private let center = NotificationCenter()
    private let payloadKey = "ranch.payload"

    /// 发布一个事件。监听者会在主线程同步收到。
    func emit<E: RanchEvent>(_ event: E) {
        center.post(name: E.channel, object: nil, userInfo: [payloadKey: event])
    }

    /// 订阅某类事件。返回的 token 需由调用方持有，释放即自动退订。
    func observe<E: RanchEvent>(_ type: E.Type,
                                handler: @escaping (E) -> Void) -> EventToken {
        let key = payloadKey
        let observer = center.addObserver(forName: E.channel, object: nil, queue: nil) { note in
            if let payload = note.userInfo?[key] as? E {
                handler(payload)
            }
        }
        return EventToken(center: center, observer: observer)
    }
}

/// 订阅凭证：销毁时自动从 NotificationCenter 移除监听，避免悬挂。
final class EventToken {
    private weak var center: NotificationCenter?
    private let observer: NSObjectProtocol

    init(center: NotificationCenter, observer: NSObjectProtocol) {
        self.center = center
        self.observer = observer
    }

    deinit {
        center?.removeObserver(observer)
    }
}

// MARK: - 领域事件定义

/// 一张牌被某动物吃掉。
struct TileConsumedEvent: RanchEvent {
    let habitatID: UUID
    let species: SpeciesKind
    let tile: MahjongTile
    let wasPreferred: Bool
}

/// 动物进入开心情绪。
struct AnimalHappyEvent: RanchEvent {
    let habitatID: UUID
    let species: SpeciesKind
}

/// 动物陷入愤怒（长期没吃到喜欢的牌）。
struct AnimalAngryEvent: RanchEvent {
    let habitatID: UUID
    let species: SpeciesKind
}

/// 产出了一份资源。
struct HarvestYieldedEvent: RanchEvent {
    let habitatID: UUID
    let resource: ResourceKind
    let amount: Int
}

/// 新物种被发现 / 解锁（图鉴新增）。
struct CreatureDiscoveredEvent: RanchEvent {
    let species: SpeciesKind
}

/// 稀有动物解锁（触发橱窗高亮、特效）。
struct RareAnimalUnlockedEvent: RanchEvent {
    let species: SpeciesKind
}

/// 金币余额变化。
struct CoinBalanceChangedEvent: RanchEvent {
    let balance: Int
}

/// 宝石余额变化。
struct GemBalanceChangedEvent: RanchEvent {
    let balance: Int
}

/// 天气切换。
struct WeatherShiftedEvent: RanchEvent {
    let weather: WeatherKind
}

/// 昼夜切换。
struct DayPhaseShiftedEvent: RanchEvent {
    let isNight: Bool
}

/// 新的一天开始（推进游戏进程 / 刷新每日任务）。
struct NewRanchDayEvent: RanchEvent {
    let dayCount: Int
}

/// 某项每日任务进度更新或完成。
struct TaskProgressEvent: RanchEvent {
    let taskID: String
    let isComplete: Bool
}

/// 一个新牧栏（区域 / 动物）被建造解锁。
struct HabitatRaisedEvent: RanchEvent {
    let habitatID: UUID
    let species: SpeciesKind
}

/// 离线收益结算完成。
struct OfflineSettledEvent: RanchEvent {
    let coins: Int
    let seconds: TimeInterval
}

/// 物流模块被安装（传送带/分流器/合流器）。
struct ConduitModuleInstalledEvent: RanchEvent {
    let module: ConduitModule
}

/// 自动投喂开关被切换。
struct ConduitToggledEvent: RanchEvent {
    let isActive: Bool
}

/// 一张牌被传送带自动投送到某动物（用于播放飞牌动效）。
struct TileRoutedEvent: RanchEvent {
    let habitatID: UUID
    let tile: MahjongTile
    /// 这张牌是否被择优绑定到了喜好/组合目标（影响特效强度）。
    let preferredBound: Bool
}

/// 图鉴收集达成一个里程碑（25/50/75/100%）。驱动奖励发放与庆祝。
struct CodexMilestoneReachedEvent: RanchEvent {
    let tier: MasteryTier
    let discovered: Int
    let total: Int
    /// 是否为终极“集齐全图鉴”（grandmaster），UI 据此放盛大庆祝。
    var isGrandmaster: Bool { tier == .grandmaster }
}

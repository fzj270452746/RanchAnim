//
//  TaskLedger.swift
//  Domains / HarvestDomain
//
//  每日任务台账。需求第十一节 Daily Tasks：例如 Feed 50 Animals / Produce 30 Eggs /
//  Sell 100 Milk，完成给金币/宝石奖励。本域持有当日任务集合与进度，
//  监听领域事件自动累加进度。
//

import Foundation

/// 任务度量维度。
enum TaskMetric: String, Codable {
    case feedCount          // 投喂（吃牌）次数
    case produceResource    // 产出某种资源数量
    case earnCoins          // 赚取金币
    case happyMoments       // 动物变开心次数
}

/// 单条每日任务。
struct DailyTask: Codable, Identifiable {
    let id: String
    let metric: TaskMetric
    let resource: ResourceKind?   // 仅 produceResource 用
    let target: Int
    var progress: Int
    let rewardCoins: Int
    let rewardGems: Int
    var claimed: Bool

    var isComplete: Bool { progress >= target }

    /// 任务文案。
    var caption: String {
        switch metric {
        case .feedCount:       return "Feed animals \(target) times"
        case .produceResource: return "Produce \(target) \(resource?.label ?? "items")"
        case .earnCoins:       return "Earn \(target) coins"
        case .happyMoments:    return "Make animals happy \(target) times"
        }
    }

    var rewardCaption: String {
        var parts: [String] = []
        if rewardCoins > 0 { parts.append("🪙 \(rewardCoins)") }
        if rewardGems > 0 { parts.append("💎 \(rewardGems)") }
        return parts.joined(separator: "  ")
    }
}

/// 任务台账：持有当日任务并响应事件推进进度。
final class TaskLedger {

    private let bus: EventBus
    private(set) var tasks: [DailyTask]
    /// 任务所属的天数（用于按天刷新）。
    private(set) var issuedOnDay: Int

    init(tasks: [DailyTask], issuedOnDay: Int, bus: EventBus) {
        self.tasks = tasks
        self.issuedOnDay = issuedOnDay
        self.bus = bus
    }

    /// 生成一批新的每日任务（按天数难度递增）。
    static func freshSet(forDay day: Int) -> [DailyTask] {
        let scale = 1 + day / 3
        return [
            DailyTask(id: "feed-\(day)", metric: .feedCount, resource: nil,
                      target: 20 * scale, progress: 0,
                      rewardCoins: 120 * scale, rewardGems: 0, claimed: false),
            DailyTask(id: "produce-\(day)", metric: .produceResource, resource: .egg,
                      target: 12 * scale, progress: 0,
                      rewardCoins: 90 * scale, rewardGems: 1, claimed: false),
            DailyTask(id: "earn-\(day)", metric: .earnCoins, resource: nil,
                      target: 300 * scale, progress: 0,
                      rewardCoins: 0, rewardGems: 2, claimed: false),
        ]
    }

    /// 刷新为新一天的任务。
    func refresh(forDay day: Int) {
        tasks = TaskLedger.freshSet(forDay: day)
        issuedOnDay = day
    }

    // MARK: - 进度推进（由 RanchWorld 在收到事件时转发）

    func recordFeed() { bump(.feedCount, by: 1) }

    func recordProduce(_ resource: ResourceKind, amount: Int) {
        applyAndEmit(amount: amount) { task in
            task.metric == .produceResource && task.resource == resource
        }
    }

    func recordEarn(_ coins: Int) { bump(.earnCoins, by: coins) }
    func recordHappy() { bump(.happyMoments, by: 1) }

    private func bump(_ metric: TaskMetric, by amount: Int) {
        applyAndEmit(amount: amount) { $0.metric == metric }
    }

    /// 统一推进 + 延迟发事件。
    ///
    /// 关键：先在一次独占访问内完成所有进度修改，收集需要广播的事件，
    /// **退出独占访问后再 emit**。否则 emit 是同步的，其监听者（如任务面板）
    /// 会在我们仍持有 `&tasks[i]` 写访问时回头读 `tasks`，触发
    /// “Simultaneous accesses … requires exclusive access” 运行时崩溃。
    private func applyAndEmit(amount: Int, matches: (DailyTask) -> Bool) {
        var pending: [TaskProgressEvent] = []
        for i in tasks.indices where matches(tasks[i]) {
            guard !tasks[i].isComplete else { continue }
            tasks[i].progress = min(tasks[i].target, tasks[i].progress + amount)
            pending.append(TaskProgressEvent(taskID: tasks[i].id, isComplete: tasks[i].isComplete))
        }
        // 此时已无对 tasks 的独占访问，安全广播。
        for event in pending { bus.emit(event) }
    }

    /// 领取奖励，返回 (coins, gems)。失败返回 nil。
    func claim(taskID: String) -> (coins: Int, gems: Int)? {
        guard let i = tasks.firstIndex(where: { $0.id == taskID }),
              tasks[i].isComplete, !tasks[i].claimed else { return nil }
        tasks[i].claimed = true
        return (tasks[i].rewardCoins, tasks[i].rewardGems)
    }
}

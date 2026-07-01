//
//  RanchClock.swift
//  Foundation
//
//  牧场时间推进器。负责：
//  - 累计游戏内时间，驱动“天数”推进（游戏进程解锁依赖天数）；
//  - 维护昼夜相位（夜晚动物入睡）；
//  - 不直接持有动物逻辑，只发布 NewRanchDayEvent / DayPhaseShiftedEvent。
//
//  它不是计时器单例 —— 由 RanchWorld 持有，并在每帧 tick 时被推进。
//

import Foundation

/// 牧场时钟。以“游戏内秒”累积，每 RanchClock.secondsPerDay 推进一天。
final class RanchClock {

    /// 一“牧场日”等于多少游戏内秒。为放置体验做了压缩。
    static let secondsPerDay: TimeInterval = 180   // 3 分钟一天，节奏轻快
    /// 一天中夜晚所占比例（尾段为夜）。
    static let nightFraction: Double = 0.32

    private let bus: EventBus

    /// 已经历的总游戏内秒。
    private(set) var elapsed: TimeInterval
    /// 当前天数（从 1 开始）。
    private(set) var dayCount: Int
    /// 当前是否夜晚。
    private(set) var isNight: Bool

    init(elapsed: TimeInterval, dayCount: Int, bus: EventBus) {
        self.elapsed = elapsed
        self.dayCount = max(1, dayCount)
        self.bus = bus
        // 依据 elapsed 推算初始昼夜。
        let frac = (elapsed.truncatingRemainder(dividingBy: RanchClock.secondsPerDay)) / RanchClock.secondsPerDay
        self.isNight = frac >= (1.0 - RanchClock.nightFraction)
    }

    /// 当天进度 0...1。
    var dayProgress: Double {
        (elapsed.truncatingRemainder(dividingBy: RanchClock.secondsPerDay)) / RanchClock.secondsPerDay
    }

    /// 推进时钟。返回是否跨入了新的一天。
    @discardableResult
    func advance(by dt: TimeInterval) -> Bool {
        let previousDay = Int(elapsed / RanchClock.secondsPerDay)
        elapsed += dt
        let currentDay = Int(elapsed / RanchClock.secondsPerDay)

        // 昼夜切换检测。
        let night = dayProgress >= (1.0 - RanchClock.nightFraction)
        if night != isNight {
            isNight = night
            bus.emit(DayPhaseShiftedEvent(isNight: night))
        }

        // 新的一天。
        if currentDay > previousDay {
            dayCount += (currentDay - previousDay)
            bus.emit(NewRanchDayEvent(dayCount: dayCount))
            return true
        }
        return false
    }
}

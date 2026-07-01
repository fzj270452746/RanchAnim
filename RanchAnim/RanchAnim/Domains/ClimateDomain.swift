//
//  ClimateDomain.swift
//  Domains / ClimateDomain
//
//  天气领域。每日随机一种天气，对全场产生增益/减益修正。
//  本域只描述“天气是什么、带来什么修正”，由 ClimateField 持有当前天气状态。
//

import Foundation

/// 天气种类。图标使用 SF Symbols（在 UI 层渲染）。
enum WeatherKind: String, Codable, CaseIterable {
    case sunny      // ☀️ 产量 +10%
    case rainy      // 🌧 移动速度 -10%
    case rainbow    // 🌈 Gem 掉率提升
    case snow       // ❄️ 饲料生成减慢

    var title: String {
        switch self {
        case .sunny:   return "Sunny"
        case .rainy:   return "Rainy"
        case .rainbow: return "Rainbow"
        case .snow:    return "Snow"
        }
    }

    /// SF Symbol 名称。
    var symbol: String {
        switch self {
        case .sunny:   return "sun.max.fill"
        case .rainy:   return "cloud.rain.fill"
        case .rainbow: return "rainbow"
        case .snow:    return "snowflake"
        }
    }

    /// 一句话效果说明（横幅展示）。
    var blurb: String {
        switch self {
        case .sunny:   return "Production +10%"
        case .rainy:   return "Movement −10%"
        case .rainbow: return "Gem drops boosted"
        case .snow:    return "Feed spawns slower"
        }
    }

    // MARK: - 数值修正

    /// 产量乘子。
    var productionScalar: Double {
        switch self {
        case .sunny: return 1.10
        default:     return 1.0
        }
    }

    /// 动物移动速度乘子。
    var movementScalar: Double {
        switch self {
        case .rainy: return 0.90
        default:     return 1.0
        }
    }

    /// 饲料生成间隔乘子（>1 表示更慢）。
    var feedIntervalScalar: Double {
        switch self {
        case .snow: return 1.35
        default:    return 1.0
        }
    }

    /// 宝石额外掉率加成（绝对概率，0...1）。
    var gemBonusChance: Double {
        switch self {
        case .rainbow: return 0.08
        default:       return 0.0
        }
    }

    /// 天空渐变色（顶/底，RGB 0-1），供 SpriteKit 背景使用。
    var skyGradient: (top: (CGFloat, CGFloat, CGFloat), bottom: (CGFloat, CGFloat, CGFloat)) {
        switch self {
        case .sunny:   return ((0.53, 0.81, 0.98), (0.85, 0.95, 0.78))
        case .rainy:   return ((0.44, 0.50, 0.58), (0.62, 0.68, 0.72))
        case .rainbow: return ((0.60, 0.80, 0.98), (0.96, 0.85, 0.92))
        case .snow:    return ((0.78, 0.85, 0.92), (0.93, 0.95, 0.98))
        }
    }
}

/// 天气场：持有当前天气，按天切换。
final class ClimateField {

    private let bus: EventBus
    private(set) var current: WeatherKind

    init(current: WeatherKind, bus: EventBus) {
        self.current = current
        self.bus = bus
    }

    /// 滚动到新天气（每日调用）。Rainbow 较稀有。
    func rollDailyWeather() {
        var pool: [WeatherKind] = [.sunny, .sunny, .sunny, .rainy, .rainy, .snow, .rainbow]
        // 避免连续两天完全相同造成单调。
        pool.removeAll { $0 == current && WeatherKind.allCases.count > 1 && Bool.random() }
        let next = pool.randomElement() ?? .sunny
        current = next
        bus.emit(WeatherShiftedEvent(weather: next))
    }
}

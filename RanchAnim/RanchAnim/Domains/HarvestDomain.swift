//
//  HarvestDomain.swift
//  Domains / HarvestDomain
//
//  收获领域。定义动物产出的资源种类、图标、基础售价。
//  资源自动售卖换取金币（核心循环 Produce → Sell）。
//  本域只描述资源本身；售卖结算在 HarvestPipeline 系统中进行。
//

import Foundation

/// 资源种类。普通资源换金币，宝石(Gem)为高级货币。
enum ResourceKind: String, Codable, CaseIterable {
    case wool          // 🧶 羊毛
    case milk          // 🥛 牛奶
    case egg           // 🥚 鸡蛋
    case herb          // 🌿 草药（兔子，快速）
    case bambooShoot   // 🎋 竹笋（熊猫）
    case gem           // 💎 宝石（龙 / 稀有，高级货币）
    case crystalMilk   // 🥛✨ 水晶奶（水晶牛）
    case rainbowWool   // 🧶🌈 彩虹毛（彩虹羊）

    var icon: String {
        switch self {
        case .wool:        return "🧶"
        case .milk:        return "🥛"
        case .egg:         return "🥚"
        case .herb:        return "🌿"
        case .bambooShoot: return "🎋"
        case .gem:         return "💎"
        case .crystalMilk: return "🥛"
        case .rainbowWool: return "🧶"
        }
    }

    var label: String {
        switch self {
        case .wool:        return "Wool"
        case .milk:        return "Milk"
        case .egg:         return "Egg"
        case .herb:        return "Herb"
        case .bambooShoot: return "Bamboo Shoot"
        case .gem:         return "Gem"
        case .crystalMilk: return "Crystal Milk"
        case .rainbowWool: return "Rainbow Wool"
        }
    }

    /// 是否为高级货币（宝石）。宝石不卖钱，直接进宝石余额。
    var isPremiumCurrency: Bool { self == .gem }

    /// 每单位的金币售价。宝石返回 0（走宝石余额）。
    var unitPrice: Int {
        switch self {
        case .wool:        return 4
        case .milk:        return 5
        case .egg:         return 3
        case .herb:        return 2
        case .bambooShoot: return 9
        case .gem:         return 0
        case .crystalMilk: return 22
        case .rainbowWool: return 28
        }
    }
}

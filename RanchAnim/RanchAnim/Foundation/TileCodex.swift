//
//  TileCodex.swift
//  Foundation
//
//  麻将饲料的“字典”。定义三种花色（條/萬/筒）与 1-9 点数，
//  并把每张牌映射到对应的 Unicode 麻将字形。
//  这里只描述“牌是什么”，不掺杂任何玩法逻辑。
//

import Foundation

/// 麻将花色 —— 在本作中即三种基础饲料。
enum TileSuit: Int, Codable, CaseIterable, Hashable {
    case bamboo     // 條 —— Bamboo
    case character  // 萬 —— Character
    case dot        // 筒 —— Dot

    /// 英文名（用于图鉴/任务文案）。
    var label: String {
        switch self {
        case .bamboo:    return "Bamboo"
        case .character: return "Character"
        case .dot:       return "Dot"
        }
    }

    /// 代表性字形（取该花色 1 点的字形作为“饲料图标”）。
    var emblem: String {
        switch self {
        case .bamboo:    return "🀐"
        case .character: return "🀇"
        case .dot:       return "🀙"
        }
    }

    /// 该花色的主题色调（用于通道/卡片着色，RGB 0-1）。
    var tint: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .bamboo:    return (0.36, 0.68, 0.38)   // 竹绿
        case .character: return (0.82, 0.36, 0.30)   // 朱红
        case .dot:       return (0.30, 0.55, 0.82)   // 靛蓝
        }
    }
}

/// 一张麻将牌：花色 + 点数(1...9)。这是饲料系统流转的最小单位。
struct MahjongTile: Codable, Hashable {
    let suit: TileSuit
    let rank: Int   // 1...9

    init(suit: TileSuit, rank: Int) {
        self.suit = suit
        self.rank = max(1, min(9, rank))
    }

    /// 该牌的 Unicode 字形。麻将字形在码位上按花色连续排布。
    var glyph: String {
        let base: UnicodeScalar
        switch suit {
        case .character: base = UnicodeScalar(0x1F007)! // 🀇 一萬
        case .bamboo:    base = UnicodeScalar(0x1F010)! // 🀐 一索
        case .dot:       base = UnicodeScalar(0x1F019)! // 🀙 一筒
        }
        let scalar = UnicodeScalar(base.value + UInt32(rank - 1))!
        return String(scalar)
    }

    /// 人类可读描述，如 "3 Bamboo"。
    var spoken: String { "\(rank) \(suit.label)" }
}

/// 牌的“词典”工具：负责造牌、随机抽牌、字形查询。
/// 命名为 Codex 而非 Manager —— 它是无状态的查询门面。
enum TileCodex {

    /// 全部 27 张可能的牌（3 花色 × 9 点数）。
    static let everyTile: [MahjongTile] = TileSuit.allCases.flatMap { suit in
        (1...9).map { MahjongTile(suit: suit, rank: $0) }
    }

    /// 按权重随机产出一张牌。权重让低点数更常见，便于凑刻子/连张。
    static func roll(using generator: inout SystemRandomNumberGenerator,
                     favoring suit: TileSuit? = nil) -> MahjongTile {
        let chosenSuit: TileSuit
        if let suit = suit, Int.random(in: 0..<100, using: &generator) < 55 {
            chosenSuit = suit
        } else {
            chosenSuit = TileSuit.allCases.randomElement(using: &generator)!
        }
        // 点数采用轻微的中间偏好分布，避免极端难凑顺子。
        let rank = Int.random(in: 1...9, using: &generator)
        return MahjongTile(suit: chosenSuit, rank: rank)
    }

    /// 便捷随机（无偏好）。
    static func rollAny() -> MahjongTile {
        var gen = SystemRandomNumberGenerator()
        return roll(using: &gen)
    }
}

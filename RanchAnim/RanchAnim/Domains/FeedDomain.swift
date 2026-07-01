//
//  FeedDomain.swift
//  Domains / FeedDomain
//
//  饲料喜好领域。定义动物的“胃口（Appetite）”——它喜欢吃什么样的牌，
//  以及一段“进食记忆（FeedMemory）”如何满足这些胃口。
//
//  胃口类型覆盖需求文档全部动物口味：
//  - 单一花色偏好（羊/牛/鸡）
//  - 任意牌（兔）
//  - 连续同牌刻子（熊猫：🀇🀇🀇）
//  - 完整顺子（金龙：123/456/789）
//  - 连续 N 张同花色（水晶牛：连续 5 张萬）
//  - 双花色组合（彩虹羊：條+筒）
//

import Foundation

/// 动物胃口。判定“最近吃的牌”是否满足某种组合。
enum Appetite: Codable, Equatable {

    /// 偏好某一花色（吃到该花色=preferred，否则只算普通进食）。
    case suit(TileSuit)
    /// 任意牌都喜欢（兔子）。
    case anything
    /// 连续 N 张同一张完全相同的牌（刻子/杠，熊猫 N=3）。
    case identicalRun(count: Int)
    /// 同花色连续递增顺子，长度 length（金龙=3 的顺子，如 1-2-3）。
    case sequence(length: Int)
    /// 连续 N 张同一花色（不要求同点数，水晶牛=连续 5 张萬）。
    case suitStreak(suit: TileSuit, count: Int)
    /// 两种花色的组合：最近若干张里同时出现这两种花色（彩虹羊 條+筒）。
    case suitCombo(TileSuit, TileSuit)

    /// 一句话口味描述（图鉴展示）。
    var taste: String {
        switch self {
        case .suit(let s):              return "Loves \(s.label) tiles"
        case .anything:                 return "Eats any tile"
        case .identicalRun(let n):      return "Craves \(n)-of-a-kind"
        case .sequence(let l):          return "Craves a \(l)-tile run"
        case .suitStreak(let s, let n): return "Craves \(n) \(s.label) in a row"
        case .suitCombo(let a, let b):  return "Loves \(a.label) + \(b.label)"
        }
    }
}

/// 进食记忆：记录某动物最近吃下的牌序列，供胃口判定使用。
/// 这是 ECS 中 AppetiteComponent 的内部缓冲。
struct FeedMemory {

    /// 保留的最大历史长度。
    static let capacity = 8

    private(set) var recent: [MahjongTile] = []

    /// 记录一张刚吃下的牌。
    mutating func record(_ tile: MahjongTile) {
        recent.append(tile)
        if recent.count > FeedMemory.capacity {
            recent.removeFirst(recent.count - FeedMemory.capacity)
        }
    }

    /// 清空记忆（满足组合后重置，避免一口牌反复触发）。
    mutating func clear() {
        recent.removeAll(keepingCapacity: true)
    }
}

/// 喜好判定器：给定一张刚吃下的牌与历史记忆，判断本次进食是否“命中喜好”。
/// 返回是否 preferred；对组合类胃口，命中后应清空记忆。
enum FeedMatcher {

    struct Verdict {
        let preferred: Bool
        /// 命中组合后需清空记忆，防止重复计数。
        let consumeMemory: Bool
    }

    static func evaluate(appetite: Appetite, justAte tile: MahjongTile, memory: FeedMemory) -> Verdict {
        switch appetite {

        case .anything:
            return Verdict(preferred: true, consumeMemory: false)

        case .suit(let s):
            return Verdict(preferred: tile.suit == s, consumeMemory: false)

        case .identicalRun(let count):
            // 检查记忆尾部（含当前牌）是否有 count 张完全相同的牌。
            let tail = memory.recent.suffix(count)
            let hit = tail.count == count && tail.allSatisfy { $0 == tile }
            return Verdict(preferred: hit, consumeMemory: hit)

        case .sequence(let length):
            let hit = Self.hasSequence(in: memory.recent, length: length)
            return Verdict(preferred: hit, consumeMemory: hit)

        case .suitStreak(let suit, let count):
            // 末尾连续 count 张都是该花色。
            let tail = memory.recent.suffix(count)
            let hit = tail.count == count && tail.allSatisfy { $0.suit == suit }
            return Verdict(preferred: hit, consumeMemory: hit)

        case .suitCombo(let a, let b):
            // 最近窗口里两种花色都出现过。
            let window = Set(memory.recent.suffix(5).map { $0.suit })
            let hit = window.contains(a) && window.contains(b)
            return Verdict(preferred: hit, consumeMemory: hit)
        }
    }

    /// 在牌序列中查找“同花色、点数连续递增”的顺子（取最近的窗口）。
    private static func hasSequence(in tiles: [MahjongTile], length: Int) -> Bool {
        guard tiles.count >= length else { return false }
        // 仅看最近 length 张是否构成顺子（要求玩家有意凑出连续投放）。
        let tail = Array(tiles.suffix(length))
        guard let first = tail.first else { return false }
        for i in 1..<tail.count {
            let prev = tail[i - 1], cur = tail[i]
            if cur.suit != first.suit { return false }
            if cur.rank != prev.rank + 1 { return false }
        }
        return true
    }
}

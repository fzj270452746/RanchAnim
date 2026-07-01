//
//  MasteryDomain.swift
//  Domains / CreatureDomain
//
//  收集大师域（Mastery）。这是整盘游戏的“北极星目标”——把放置经营的无尽循环
//  收束到一条清晰的长期主线：集齐全部动物图鉴 = 通关。
//
//  需求第九节明确“30~50 种动物，足够支撑长期留存”，但留存需要可见的目标感。
//  本域为图鉴收集划出 4 档里程碑（25/50/75/100%），每档授予金币+宝石奖励，
//  集齐全图鉴授予“牧场大师”荣誉。它只持有“已授予到哪一档”的状态，
//  奖励发放与庆祝由 RanchWorld / UI 通过事件驱动，符合事件化与无单例约束。
//

import Foundation

/// 图鉴收集里程碑档位。rawValue 用于存档持久化。
enum MasteryTier: String, Codable, CaseIterable, Comparable {
    case fledgling   // 25%
    case keeper      // 50%
    case rancher     // 75%
    case grandmaster // 100%

    /// 达成所需的完成度阈值（0...1）。
    var threshold: Double {
        switch self {
        case .fledgling:   return 0.25
        case .keeper:      return 0.50
        case .rancher:     return 0.75
        case .grandmaster: return 1.0
        }
    }

    /// 荣誉称号。
    var title: String {
        switch self {
        case .fledgling:   return "Fledgling Keeper"
        case .keeper:      return "Seasoned Keeper"
        case .rancher:     return "Master Rancher"
        case .grandmaster: return "Ranch Grandmaster"
        }
    }

    /// 徽章 Emoji（资源条/图鉴顶部常驻展示）。
    var badge: String {
        switch self {
        case .fledgling:   return "🌱"
        case .keeper:      return "🏅"
        case .rancher:     return "🏆"
        case .grandmaster: return "👑"
        }
    }

    /// 达成奖励。grandmaster 给最丰厚的一笔，作为“通关大奖”。
    var reward: (coins: Int, gems: Int) {
        switch self {
        case .fledgling:   return (500, 2)
        case .keeper:      return (2_000, 8)
        case .rancher:     return (6_000, 20)
        case .grandmaster: return (20_000, 88)
        }
    }

    /// 进度条与徽章主题色 RGB。
    var tint: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .fledgling:   return (0.42, 0.72, 0.42)
        case .keeper:      return (0.30, 0.62, 0.92)
        case .rancher:     return (0.66, 0.40, 0.86)
        case .grandmaster: return (0.95, 0.74, 0.24)
        }
    }

    static func < (lhs: MasteryTier, rhs: MasteryTier) -> Bool {
        lhs.threshold < rhs.threshold
    }
}

/// 收集大师台账。持有“已授予过的里程碑”集合，判定新达成并对外报告。
/// 它不直接发奖励，也不直接弹 UI —— 只回答“这次进度推进新解锁了哪些档位”。
final class MasteryLedger {

    /// 已授予奖励的里程碑（避免重复发放）。
    private(set) var grantedTiers: Set<MasteryTier>

    init(grantedTiers: Set<MasteryTier>) {
        self.grantedTiers = grantedTiers
    }

    /// 当前完成度（0...1）下，玩家应当达成的最高档位（仅看阈值，不看是否已领）。
    func highestReached(progress: Double) -> MasteryTier? {
        MasteryTier.allCases
            .filter { progress + 1e-9 >= $0.threshold }
            .max()
    }

    /// 已授予的最高档位（用于常驻徽章展示）。
    var currentBadgeTier: MasteryTier? { grantedTiers.max() }

    /// 评估当前完成度：返回“本次新跨过、尚未授予”的里程碑（按从低到高排序）。
    /// 调用方据此发奖励与庆祝，并需调用 markGranted 落账。
    func newlyUnlocked(progress: Double) -> [MasteryTier] {
        MasteryTier.allCases
            .filter { progress + 1e-9 >= $0.threshold && !grantedTiers.contains($0) }
            .sorted()
    }

    /// 把若干档位标记为已授予。
    func markGranted(_ tiers: [MasteryTier]) {
        tiers.forEach { grantedTiers.insert($0) }
    }

    /// 静默对账：把当前完成度下本应达成的档位直接记为已授予，但不触发奖励/庆祝。
    /// 用于老存档首次接入本系统、或新开局已含初始物种时，避免回归即被弹窗轰炸。
    func reconcileSilently(progress: Double) {
        for tier in MasteryTier.allCases where progress + 1e-9 >= tier.threshold {
            grantedTiers.insert(tier)
        }
    }
}

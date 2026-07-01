//
//  CreatureEntity.swift
//  Systems (ECS)
//
//  ECS 风格的动物实体。需求明确要求：
//  AnimalEntity 拥有 HungerComponent / MoodComponent / MovementComponent 等组件，
//  逻辑由 System 推进，而非传统 MVC。
//
//  这里 CreatureEntity 是“组件袋”，自身不含业务逻辑；
//  状态推进由 FeedingPipeline / MoodEngine / ProductionLoop 等系统完成。
//

import Foundation
import CoreGraphics

/// 情绪枚举（需求第七节）。
enum Mood: String, Codable {
    case happy, normal, angry, sleeping

    var face: String {
        switch self {
        case .happy:    return "😊"
        case .normal:   return "😐"
        case .angry:    return "😡"
        case .sleeping: return "😴"
        }
    }

    /// 产量乘子。
    var productionScalar: Double {
        switch self {
        case .happy:    return 1.20
        case .normal:   return 1.00
        case .angry:    return 0.50
        case .sleeping: return 0.0   // 睡眠不生产，但也不掉满意度
        }
    }
}

// MARK: - 组件

/// 饥饿组件：记录上次进食时间与饱食度。
struct HungerComponent {
    /// 距上次进食的游戏内秒。
    var sinceLastMeal: TimeInterval = 0
    /// 距上次“吃到喜欢的牌”的游戏内秒（决定是否变愤怒）。
    var sincePreferredMeal: TimeInterval = 0
}

/// 情绪组件：当前情绪 + 满意度积分。
struct MoodComponent {
    var mood: Mood = .normal
    /// 满意度 0...1。喜欢的牌 +，长期吃不到 -。
    var satisfaction: Double = 0.6
}

/// 移动组件：动物在牧栏内向目标牌移动的轻量寻路状态。
struct MovementComponent {
    /// 归一化位置（0=远离喂食口，1=到达喂食口）。
    var advance: Double = 0
    /// 是否正在朝牌移动。
    var seeking: Bool = false
}

/// 生产组件：产出计时与累计。
struct ProductionComponent {
    /// 本轮产出已累积的游戏内秒。
    var brewed: TimeInterval = 0
    /// 历史累计产出次数（图鉴/统计）。
    var lifetimeYields: Int = 0
}

/// 胃口组件：包裹静态胃口 + 进食记忆缓冲。
struct AppetiteComponent {
    let appetite: Appetite
    var memory = FeedMemory()
}

// MARK: - 实体

/// 一个“牧栏中的动物”实体。包含其所有运行时组件与所属物种。
final class CreatureEntity {

    let id: UUID
    let species: SpeciesKind

    var hunger = HungerComponent()
    var moodState = MoodComponent()
    var movement = MovementComponent()
    var production = ProductionComponent()
    var appetiteState: AppetiteComponent

    /// 该动物所在牧栏的喂食队列（玩家投放的牌，FIFO）。
    var lane: [MahjongTile] = []

    /// 静态档案的便捷访问。
    var profile: SpeciesProfile { SpeciesCodex.profile(species) }

    init(species: SpeciesKind, id: UUID = UUID()) {
        self.id = id
        self.species = species
        self.appetiteState = AppetiteComponent(appetite: SpeciesCodex.profile(species).appetite)
    }
}

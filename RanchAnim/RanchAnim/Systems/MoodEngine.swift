//
//  MoodEngine.swift
//  Systems (ECS)
//
//  情绪引擎。依据进食情况与昼夜，更新每个动物的满意度与情绪枚举。
//  纯函数式：输入实体当前状态 + 环境，输出新情绪；副作用仅为发布事件。
//

import Foundation

/// 情绪引擎：一个无状态的系统，按帧推进所有动物的情绪。
struct MoodEngine {

    /// 满意度自然衰减速率（每游戏内秒）。
    private let decayPerSecond = 0.018
    /// 吃到喜欢的牌时满意度增量。
    private let preferredBoost = 0.28
    /// 吃到普通牌时的小幅增量。
    private let plainBoost = 0.06
    /// 多久“没吃到喜欢的牌”就转为愤怒（游戏内秒）。
    private let angerThreshold: TimeInterval = 14

    /// 推进单个动物的情绪。isNight 控制睡眠。
    /// 返回情绪是否发生变化（供场景刷新表情）。
    @discardableResult
    func step(_ entity: CreatureEntity, dt: TimeInterval, isNight: Bool, bus: EventBus) -> Bool {
        let previous = entity.moodState.mood

        // 夜晚：进入睡眠（兔子等仍可微量活动，这里统一入睡以贴合需求）。
        if isNight {
            entity.moodState.mood = .sleeping
            // 睡眠期间满意度缓慢回中，不触发愤怒。
            entity.moodState.satisfaction += (0.5 - entity.moodState.satisfaction) * 0.02
            return previous != .sleeping
        }

        // 白天：满意度自然衰减。
        entity.moodState.satisfaction = max(0, entity.moodState.satisfaction - decayPerSecond * dt)
        entity.hunger.sincePreferredMeal += dt

        // 依据满意度与“多久没吃到喜欢的牌”判定情绪。
        let newMood: Mood
        if entity.hunger.sincePreferredMeal > angerThreshold || entity.moodState.satisfaction < 0.2 {
            newMood = .angry
        } else if entity.moodState.satisfaction > 0.72 {
            newMood = .happy
        } else {
            newMood = .normal
        }
        entity.moodState.mood = newMood

        // 情绪跃迁时发布领域事件。
        if newMood != previous {
            switch newMood {
            case .happy:
                bus.emit(AnimalHappyEvent(habitatID: entity.id, species: entity.species))
            case .angry:
                bus.emit(AnimalAngryEvent(habitatID: entity.id, species: entity.species))
            default:
                break
            }
            return true
        }
        return false
    }

    /// 进食后即时调整满意度。
    func registerMeal(_ entity: CreatureEntity, preferred: Bool) {
        if preferred {
            entity.moodState.satisfaction = min(1.0, entity.moodState.satisfaction + preferredBoost)
            entity.hunger.sincePreferredMeal = 0
        } else {
            entity.moodState.satisfaction = min(1.0, entity.moodState.satisfaction + plainBoost)
        }
        entity.hunger.sinceLastMeal = 0
    }
}

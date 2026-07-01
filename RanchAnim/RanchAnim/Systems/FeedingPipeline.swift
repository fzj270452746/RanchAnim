//
//  FeedingPipeline.swift
//  Systems (ECS)
//
//  进食管线。需求核心玩法：玩家不能直接喂，只能往牧栏投放牌（Feed Lane）；
//  动物会“主动移动”去吃匹配的牌。本系统推进：
//  - 动物朝队首牌移动（MovementComponent）；
//  - 到达后吃下队首牌，更新进食记忆与喜好判定；
//  - 命中喜好则提升满意度并标记“可优先产出”；
//  - 发布 TileConsumedEvent。
//
//  它把“吃牌”这一步与“情绪/生产”解耦：本系统只负责把牌变成一次“进食结果”。
//

import Foundation

struct FeedingPipeline {

    /// 动物每游戏内秒的基础移动进度（advance 增量）。
    private let baseMoveRate = 1.8

    private let moodEngine = MoodEngine()

    /// 一次进食的结果。
    struct MealOutcome {
        let ate: Bool
        let preferred: Bool
        let tile: MahjongTile?
    }

    /// 推进单个动物的进食。weather 影响移动速度；isNight 时不进食。
    @discardableResult
    func step(_ entity: CreatureEntity,
              dt: TimeInterval,
              weather: WeatherKind,
              isNight: Bool,
              bus: EventBus) -> MealOutcome {

        // 夜晚不进食。
        guard !isNight else {
            entity.movement.seeking = false
            return MealOutcome(ate: false, preferred: false, tile: nil)
        }

        // 队列为空：原地待命，移动进度回落。
        guard let target = entity.lane.first else {
            entity.movement.seeking = false
            entity.movement.advance = max(0, entity.movement.advance - baseMoveRate * dt * 0.5)
            return MealOutcome(ate: false, preferred: false, tile: nil)
        }

        // 朝牌移动。
        entity.movement.seeking = true
        let rate = baseMoveRate * weather.movementScalar
        entity.movement.advance += rate * dt

        // 尚未到达。
        guard entity.movement.advance >= 1.0 else {
            return MealOutcome(ate: false, preferred: false, tile: nil)
        }

        // 到达喂食口：吃下队首牌。
        entity.movement.advance = 0
        entity.lane.removeFirst()
        entity.appetiteState.memory.record(target)

        // 喜好判定。
        let verdict = FeedMatcher.evaluate(appetite: entity.appetiteState.appetite,
                                           justAte: target,
                                           memory: entity.appetiteState.memory)
        if verdict.consumeMemory {
            entity.appetiteState.memory.clear()
        }

        // 更新情绪。
        moodEngine.registerMeal(entity, preferred: verdict.preferred)

        // 发布事件。
        bus.emit(TileConsumedEvent(habitatID: entity.id,
                                   species: entity.species,
                                   tile: target,
                                   wasPreferred: verdict.preferred))

        return MealOutcome(ate: true, preferred: verdict.preferred, tile: target)
    }
}

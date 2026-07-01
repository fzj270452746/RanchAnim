//
//  ProductionLoop.swift
//  Systems (ECS)
//
//  生产循环（HarvestPipeline 的产出端）。动物进食后按时间酿造资源，
//  产量 = 基础产量 × 情绪乘子 × 天气乘子。命中喜好会加速本轮酿造。
//  产出时发布 HarvestYieldedEvent；宝石类资源可被天气彩虹额外加成。
//

import Foundation

struct ProductionLoop {

    /// 命中喜好后给予的本轮酿造加速（缩短间隔比例）。
    private let preferredBrewBonus = 0.45

    /// 推进单个动物的生产。返回本帧产出的资源（可能为空）。
    /// recentlyPreferred: 本帧是否刚吃到喜欢的牌（用于加速）。
    @discardableResult
    func step(_ entity: CreatureEntity,
              dt: TimeInterval,
              recentlyPreferred: Bool,
              weather: WeatherKind,
              isNight: Bool,
              bus: EventBus,
              gemRoll: () -> Bool) -> (resource: ResourceKind, amount: Int)? {

        // 睡眠不生产。
        guard !isNight, entity.moodState.mood != .sleeping else { return nil }

        let profile = entity.profile

        // 酿造推进：满意度高的动物略快。
        let satisfactionPace = 0.6 + entity.moodState.satisfaction * 0.6   // 0.6...1.2
        var gain = dt * satisfactionPace
        if recentlyPreferred {
            gain += profile.baseInterval * preferredBrewBonus
        }
        entity.production.brewed += gain

        guard entity.production.brewed >= profile.baseInterval else { return nil }
        entity.production.brewed -= profile.baseInterval

        // 计算产量：基础 × 情绪 × 天气。
        let moodScalar = entity.moodState.mood.productionScalar
        let weatherScalar = weather.productionScalar
        let scaled = Double(profile.yieldAmount) * moodScalar * weatherScalar
        var amount = max(1, Int(scaled.rounded()))

        entity.production.lifetimeYields += 1

        // 彩虹天气：非宝石产物有机会额外掉落一颗宝石。
        let resource = profile.produces
        if !resource.isPremiumCurrency, weather == .rainbow, gemRoll() {
            // 额外发一份宝石事件。
            bus.emit(HarvestYieldedEvent(habitatID: entity.id, resource: .gem, amount: 1))
        }

        // 主产出事件。
        if resource.isPremiumCurrency {
            amount = max(1, Int((Double(profile.yieldAmount) * weatherScalar).rounded()))
        }
        bus.emit(HarvestYieldedEvent(habitatID: entity.id, resource: resource, amount: amount))
        return (resource, amount)
    }
}

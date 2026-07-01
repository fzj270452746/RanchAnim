//
//  DiscoveryEngine.swift
//  Systems (ECS)
//
//  发现引擎。需求第十节稀有动物机制：稀有物种以 0.1%~1% 概率随机出现。
//  本系统按经过时间累计判定是否“发现”一个尚未拥有的稀有物种，
//  命中后发布 CreatureDiscoveredEvent / RareAnimalUnlockedEvent。
//
//  天气 Rainbow 会提升发现概率，呼应“Gem 掉率提升”的稀有主题。
//

import Foundation

struct DiscoveryEngine {

    /// 尝试发现一个稀有动物。
    /// - ownedOrUnlocked: 已拥有或已解锁的物种集合（不再重复发现）。
    /// - highestRegionUnlocked: 当前已解锁的最高区域，限制可发现池。
    /// 返回被发现的物种（若有）。
    func attempt(dt: TimeInterval,
                 weather: WeatherKind,
                 unlockedRegions: Set<RanchRegion>,
                 alreadyHave: Set<SpeciesKind>,
                 bus: EventBus) -> SpeciesKind? {

        // 把“每小时概率”换算为本帧概率。游戏内 1 小时 = 3600 游戏秒。
        let hours = dt / 3600.0
        let rainbowMultiplier = (weather == .rainbow) ? 2.0 : 1.0

        // 候选：可发现、所在区域已解锁、尚未拥有。
        let candidates = SpeciesCodex.discoverables.filter {
            unlockedRegions.contains($0.region) && !alreadyHave.contains($0.kind)
        }
        guard !candidates.isEmpty else { return nil }

        for profile in candidates {
            guard case .discovery(let chancePerHour) = profile.unlock else { continue }
            let p = min(1.0, chancePerHour * hours * rainbowMultiplier)
            if Double.random(in: 0...1) < p {
                bus.emit(CreatureDiscoveredEvent(species: profile.kind))
                bus.emit(RareAnimalUnlockedEvent(species: profile.kind))
                return profile.kind
            }
        }
        return nil
    }
}

//
//  PastureBoard.swift
//  Domains / CreatureDomain
//
//  牧场布局板（Pasture Board）。持有当前已建造的所有牧栏（每个牧栏 = 一只动物实体），
//  以及已解锁区域、已发现物种图鉴。负责建造、解锁判定、图鉴登记。
//  它是“拥有哪些动物”的真相源，由 RanchWorld 持有并注入给场景。
//

import Foundation

final class PastureBoard {

    private let bus: EventBus

    /// 当前在场的动物实体（牧栏）。顺序即展示顺序。
    private(set) var habitats: [CreatureEntity]
    /// 已解锁区域。
    private(set) var unlockedRegions: Set<RanchRegion>
    /// 已发现/登记进图鉴的物种（含发现时间）。
    private(set) var codexEntries: [SpeciesKind: Date]

    init(habitats: [CreatureEntity],
         unlockedRegions: Set<RanchRegion>,
         codexEntries: [SpeciesKind: Date],
         bus: EventBus) {
        self.habitats = habitats
        self.unlockedRegions = unlockedRegions
        self.codexEntries = codexEntries
        self.bus = bus
    }

    /// 已拥有的物种集合。
    var ownedSpecies: Set<SpeciesKind> { Set(habitats.map { $0.species }) }

    /// 是否已拥有某物种的牧栏。
    func owns(_ kind: SpeciesKind) -> Bool { ownedSpecies.contains(kind) }

    // MARK: - 建造

    /// 建造一个新牧栏（动物）。会登记图鉴并发布事件。
    @discardableResult
    func raiseHabitat(for kind: SpeciesKind) -> CreatureEntity {
        let entity = CreatureEntity(species: kind)
        habitats.append(entity)
        registerInCodex(kind)
        bus.emit(HabitatRaisedEvent(habitatID: entity.id, species: kind))
        return entity
    }

    /// 移除一个牧栏（后期玩法预留，例如重排）。
    func removeHabitat(id: UUID) {
        habitats.removeAll { $0.id == id }
    }

    /// 登记图鉴。首次登记发布 CreatureDiscoveredEvent。
    func registerInCodex(_ kind: SpeciesKind) {
        guard codexEntries[kind] == nil else { return }
        codexEntries[kind] = Date()
        bus.emit(CreatureDiscoveredEvent(species: kind))
    }

    // MARK: - 区域解锁

    /// 解锁一个区域。
    func unlock(region: RanchRegion) {
        unlockedRegions.insert(region)
    }

    func isRegionUnlocked(_ region: RanchRegion) -> Bool {
        unlockedRegions.contains(region)
    }

    /// 图鉴完成度 0...1。
    var codexProgress: Double {
        Double(codexEntries.count) / Double(max(1, SpeciesCodex.total))
    }
}

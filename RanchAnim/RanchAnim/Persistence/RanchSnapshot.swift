//
//  RanchSnapshot.swift
//  Persistence
//
//  存档快照。需求要求用 Codable + FileManager 形成独立存档系统，不用 Realm/CoreData。
//  RanchSnapshot 是整盘游戏的可序列化镜像；SaveArchive 负责落盘与读取。
//

import Foundation

/// 单个牧栏的可存档状态。
struct HabitatSnapshot: Codable {
    let id: UUID
    let species: SpeciesKind
    var satisfaction: Double
    var lifetimeYields: Int
    var lane: [MahjongTile]
}

/// 整盘游戏的存档镜像。
struct RanchSnapshot: Codable {

    /// 存档格式版本，便于未来迁移。
    var schemaVersion: Int = 1

    // 时间
    var clockElapsed: TimeInterval
    var dayCount: Int
    /// 上次离场的真实世界时间戳（用于离线收益）。
    var lastSeen: Date

    // 经济
    var coins: Int
    var gems: Int
    var lifetimeCoins: Int

    // 天气
    var weather: WeatherKind

    // 牌盘
    var tray: [MahjongTile]

    // 牧栏 + 图鉴 + 区域
    var habitats: [HabitatSnapshot]
    var unlockedRegions: [RanchRegion]
    var codexEntries: [String: Date]   // SpeciesKind.rawValue -> 发现时间

    // 任务
    var tasks: [DailyTask]
    var tasksIssuedOnDay: Int

    // 物流（传送带/分流器/合流器）。可选 + 默认，保证旧存档无字段也能解码。
    var conduitModules: [String]? = nil
    var conduitActive: Bool? = nil

    // 收集大师：已授予的图鉴里程碑档位。可选 + 默认，兼容旧存档。
    var masteryTiers: [String]? = nil

    /// 全新存档：开局拥有羊与牛（需求 Day1 解锁 Sheep / Cow）。
    static func newGame() -> RanchSnapshot {
        let sheep = HabitatSnapshot(id: UUID(), species: .sheep, satisfaction: 0.6, lifetimeYields: 0, lane: [])
        let cow = HabitatSnapshot(id: UUID(), species: .cow, satisfaction: 0.6, lifetimeYields: 0, lane: [])
        let now = Date()
        return RanchSnapshot(
            schemaVersion: 1,
            clockElapsed: 0,
            dayCount: 1,
            lastSeen: now,
            coins: 60,
            gems: 0,
            lifetimeCoins: 0,
            weather: .sunny,
            tray: [],
            habitats: [sheep, cow],
            unlockedRegions: [.meadow],
            codexEntries: [SpeciesKind.sheep.rawValue: now, SpeciesKind.cow.rawValue: now],
            tasks: TaskLedger.freshSet(forDay: 1),
            tasksIssuedOnDay: 1,
            conduitModules: [],
            conduitActive: false,
            masteryTiers: []
        )
    }
}

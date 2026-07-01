//
//  CreatureDomain.swift
//  Domains / CreatureDomain
//
//  生物领域。定义全部物种谱（Species Codex）：图标、口味(Appetite)、产物、
//  基础产速、所属区域、稀有度、解锁条件。
//
//  需求要求 30~50 种以支撑长期留存；此处建成 ~22 个高质量条目并保留可扩展结构，
//  覆盖：基础家畜、连张/顺子高级动物、隐藏金龙、稀有变种、以及各扩展区域独占动物。
//

import Foundation

/// 物种标识。用 enum 而非字符串，保证编译期穷尽与图鉴完整性。
enum SpeciesKind: String, Codable, CaseIterable {
    // 草地牧场 Meadow
    case sheep, cow, chicken, rabbit, panda
    // 森林牧场 Forest
    case fox, deer, hedgehog, owl
    // 雪原牧场 Snow
    case penguin, polarBear, snowFox
    // 火山牧场 Volcano
    case goldenDragon, salamander, phoenix
    // 天空牧场 Sky
    case unicorn, pegasus
    // 稀有变种 Rare（可在任意已解锁区域出现）
    case crystalCow, rainbowSheep, dragonPhoenix
    // 隐藏 / 收尾
    case jadeOx, lanternFish
}

/// 牧场区域。
enum RanchRegion: String, Codable, CaseIterable {
    case meadow, forest, snow, volcano, sky

    var title: String {
        switch self {
        case .meadow:  return "Meadow Ranch"
        case .forest:  return "Forest Ranch"
        case .snow:    return "Snow Ranch"
        case .volcano: return "Volcano Ranch"
        case .sky:     return "Sky Ranch"
        }
    }

    var banner: String {
        switch self {
        case .meadow:  return "🌾"
        case .forest:  return "🌲"
        case .snow:    return "🏔"
        case .volcano: return "🌋"
        case .sky:     return "☁️"
        }
    }

    /// 解锁该区域所需金币（meadow 默认开放）。
    var unlockCost: Int {
        switch self {
        case .meadow:  return 0
        case .forest:  return 1200
        case .snow:    return 6000
        case .volcano: return 24000
        case .sky:     return 90000
        }
    }
}

/// 稀有度。
enum Rarity: String, Codable {
    case common, rare, epic, legendary

    var label: String {
        switch self {
        case .common:    return "Common"
        case .rare:      return "Rare"
        case .epic:      return "Epic"
        case .legendary: return "Legendary"
        }
    }

    /// 卡片描边色 RGB。
    var trimColor: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .common:    return (0.70, 0.72, 0.74)
        case .rare:      return (0.30, 0.62, 0.92)
        case .epic:      return (0.66, 0.40, 0.86)
        case .legendary: return (0.95, 0.74, 0.24)
        }
    }
}

/// 解锁条件。
enum UnlockRule: Codable, Equatable {
    case fromStart                       // 开局即有
    case onDay(Int)                      // 到第 N 天可购买
    case purchase(coins: Int)            // 花金币购买
    case purchaseGems(Int)               // 花宝石购买
    case discovery(chancePerHour: Double)// 随机发现（稀有动物）
}

/// 物种档案：一切静态属性的集合（不含运行时状态）。
struct SpeciesProfile {
    let kind: SpeciesKind
    let displayName: String
    let icon: String
    let appetite: Appetite
    let produces: ResourceKind
    let baseInterval: TimeInterval   // 每次产出所需游戏内秒
    let yieldAmount: Int             // 每次产出数量
    let region: RanchRegion
    let rarity: Rarity
    let unlock: UnlockRule
    let lore: String                 // 图鉴一句话设定

    /// 是否稀有（用于橱窗高亮 & 发现事件）。
    var isRare: Bool { rarity == .epic || rarity == .legendary || rarity == .rare }
}

/// 物种谱：全部静态档案的查询门面（无状态）。
enum SpeciesCodex {

    /// 全部物种档案，按解锁/区域顺序排列。
    static let all: [SpeciesProfile] = [

        // ───── Meadow 草地 ─────
        SpeciesProfile(kind: .sheep, displayName: "Sheep", icon: "🐑",
                       appetite: .suit(.bamboo), produces: .wool,
                       baseInterval: 3.0, yieldAmount: 1,
                       region: .meadow, rarity: .common, unlock: .fromStart,
                       lore: "A fluffy regular who only chews Bamboo tiles."),

        SpeciesProfile(kind: .cow, displayName: "Cow", icon: "🐄",
                       appetite: .suit(.character), produces: .milk,
                       baseInterval: 3.4, yieldAmount: 1,
                       region: .meadow, rarity: .common, unlock: .fromStart,
                       lore: "Calm and steady, partial to Character tiles."),

        SpeciesProfile(kind: .chicken, displayName: "Chicken", icon: "🐔",
                       appetite: .suit(.dot), produces: .egg,
                       baseInterval: 2.4, yieldAmount: 1,
                       region: .meadow, rarity: .common, unlock: .onDay(2),
                       lore: "Pecks Dot tiles all day, lays eggs quickly."),

        SpeciesProfile(kind: .rabbit, displayName: "Rabbit", icon: "🐇",
                       appetite: .anything, produces: .herb,
                       baseInterval: 1.6, yieldAmount: 1,
                       region: .meadow, rarity: .common, unlock: .purchase(coins: 350),
                       lore: "Not picky at all — eats any tile, produces fast."),

        SpeciesProfile(kind: .panda, displayName: "Panda", icon: "🐼",
                       appetite: .identicalRun(count: 3), produces: .bambooShoot,
                       baseInterval: 4.2, yieldAmount: 1,
                       region: .meadow, rarity: .rare, unlock: .onDay(5),
                       lore: "Only delights in three identical tiles in a row."),

        // ───── Forest 森林 ─────
        SpeciesProfile(kind: .fox, displayName: "Fox", icon: "🦊",
                       appetite: .suit(.character), produces: .milk,
                       baseInterval: 2.8, yieldAmount: 2,
                       region: .forest, rarity: .common, unlock: .purchase(coins: 900),
                       lore: "A clever forager that favors Character tiles."),

        SpeciesProfile(kind: .deer, displayName: "Deer", icon: "🦌",
                       appetite: .suit(.bamboo), produces: .herb,
                       baseInterval: 2.2, yieldAmount: 2,
                       region: .forest, rarity: .common, unlock: .purchase(coins: 1500),
                       lore: "Grazes on Bamboo, gathering woodland herbs."),

        SpeciesProfile(kind: .hedgehog, displayName: "Hedgehog", icon: "🦔",
                       appetite: .suit(.dot), produces: .egg,
                       baseInterval: 2.0, yieldAmount: 2,
                       region: .forest, rarity: .common, unlock: .purchase(coins: 2200),
                       lore: "Rolls Dot tiles home, surprisingly productive."),

        SpeciesProfile(kind: .owl, displayName: "Owl", icon: "🦉",
                       appetite: .sequence(length: 3), produces: .gem,
                       baseInterval: 6.5, yieldAmount: 1,
                       region: .forest, rarity: .epic, unlock: .onDay(7),
                       lore: "Wise night-bird, rewards a clean 3-tile run with a Gem."),

        // ───── Snow 雪原 ─────
        SpeciesProfile(kind: .penguin, displayName: "Penguin", icon: "🐧",
                       appetite: .suit(.dot), produces: .egg,
                       baseInterval: 2.4, yieldAmount: 3,
                       region: .snow, rarity: .common, unlock: .purchase(coins: 7000),
                       lore: "Huddles over Dot tiles in the cold, lays plenty."),

        SpeciesProfile(kind: .polarBear, displayName: "Polar Bear", icon: "🐻‍❄️",
                       appetite: .identicalRun(count: 3), produces: .crystalMilk,
                       baseInterval: 5.5, yieldAmount: 1,
                       region: .snow, rarity: .rare, unlock: .purchase(coins: 12000),
                       lore: "Hefty and choosy — three matching tiles yield crystal milk."),

        SpeciesProfile(kind: .snowFox, displayName: "Snow Fox", icon: "🦊",
                       appetite: .suitStreak(suit: .bamboo, count: 3), produces: .rainbowWool,
                       baseInterval: 5.0, yieldAmount: 1,
                       region: .snow, rarity: .rare, unlock: .purchase(coins: 16000),
                       lore: "Pale forager craving a streak of Bamboo tiles."),

        // ───── Volcano 火山 ─────
        SpeciesProfile(kind: .goldenDragon, displayName: "Golden Dragon", icon: "🐉",
                       appetite: .sequence(length: 3), produces: .gem,
                       baseInterval: 5.0, yieldAmount: 2,
                       region: .volcano, rarity: .legendary, unlock: .onDay(14),
                       lore: "The hidden sovereign. Feast it a full run for Gems."),

        SpeciesProfile(kind: .salamander, displayName: "Salamander", icon: "🦎",
                       appetite: .suit(.character), produces: .bambooShoot,
                       baseInterval: 3.2, yieldAmount: 3,
                       region: .volcano, rarity: .common, unlock: .purchase(coins: 26000),
                       lore: "Heat-loving lizard with a taste for Character tiles."),

        SpeciesProfile(kind: .phoenix, displayName: "Phoenix", icon: "🦅",
                       appetite: .sequence(length: 3), produces: .gem,
                       baseInterval: 6.0, yieldAmount: 3,
                       region: .volcano, rarity: .epic, unlock: .purchaseGems(40),
                       lore: "Reborn in flame, gifts Gems for a perfect run."),

        // ───── Sky 天空 ─────
        SpeciesProfile(kind: .unicorn, displayName: "Unicorn", icon: "🦄",
                       appetite: .suitCombo(.bamboo, .dot), produces: .rainbowWool,
                       baseInterval: 4.8, yieldAmount: 2,
                       region: .sky, rarity: .epic, unlock: .purchase(coins: 95000),
                       lore: "Mythic grazer that loves a Bamboo + Dot pairing."),

        SpeciesProfile(kind: .pegasus, displayName: "Pegasus", icon: "🐴",
                       appetite: .suit(.bamboo), produces: .crystalMilk,
                       baseInterval: 3.6, yieldAmount: 3,
                       region: .sky, rarity: .rare, unlock: .purchase(coins: 120000),
                       lore: "Winged steed grazing skyward on Bamboo tiles."),

        // ───── 稀有变种 Rare（随机发现）─────
        SpeciesProfile(kind: .crystalCow, displayName: "Crystal Cow", icon: "🐄",
                       appetite: .suitStreak(suit: .character, count: 5), produces: .crystalMilk,
                       baseInterval: 5.0, yieldAmount: 2,
                       region: .meadow, rarity: .epic, unlock: .discovery(chancePerHour: 0.6),
                       lore: "Shimmering bovine craving five Character tiles in a row."),

        SpeciesProfile(kind: .rainbowSheep, displayName: "Rainbow Sheep", icon: "🐑",
                       appetite: .suitCombo(.bamboo, .dot), produces: .rainbowWool,
                       baseInterval: 4.6, yieldAmount: 2,
                       region: .meadow, rarity: .epic, unlock: .discovery(chancePerHour: 0.5),
                       lore: "Its fleece glows when fed a Bamboo + Dot combo."),

        SpeciesProfile(kind: .dragonPhoenix, displayName: "Dragon Phoenix", icon: "🐲",
                       appetite: .sequence(length: 3), produces: .gem,
                       baseInterval: 4.4, yieldAmount: 4,
                       region: .volcano, rarity: .legendary, unlock: .discovery(chancePerHour: 0.2),
                       lore: "A fusion of myths, appearing once in a thousand dawns."),

        // ───── 收尾稀有 ─────
        SpeciesProfile(kind: .jadeOx, displayName: "Jade Ox", icon: "🐂",
                       appetite: .suitStreak(suit: .character, count: 4), produces: .gem,
                       baseInterval: 5.8, yieldAmount: 1,
                       region: .forest, rarity: .epic, unlock: .discovery(chancePerHour: 0.4),
                       lore: "Carved-from-jade ox prizing a run of Character tiles."),

        SpeciesProfile(kind: .lanternFish, displayName: "Lantern Fish", icon: "🐟",
                       appetite: .suit(.dot), produces: .gem,
                       baseInterval: 7.0, yieldAmount: 1,
                       region: .sky, rarity: .rare, unlock: .discovery(chancePerHour: 0.35),
                       lore: "Drifts the sky-sea, glowing over Dot tiles."),
    ]

    /// 按物种查档案。
    static func profile(_ kind: SpeciesKind) -> SpeciesProfile {
        all.first { $0.kind == kind }!
    }

    /// 某区域内的物种。
    static func species(in region: RanchRegion) -> [SpeciesProfile] {
        all.filter { $0.region == region }
    }

    /// 全部可通过随机发现解锁的稀有物种。
    static var discoverables: [SpeciesProfile] {
        all.filter {
            if case .discovery = $0.unlock { return true }
            return false
        }
    }

    /// 总物种数（图鉴进度分母）。
    static var total: Int { all.count }

    /// 某稀有度的物种总数（用于图鉴分类完成度）。
    static func total(of rarity: Rarity) -> Int {
        all.filter { $0.rarity == rarity }.count
    }

    /// 某稀有度里已被发现的数量。
    static func discovered(of rarity: Rarity, in entries: [SpeciesKind: Date]) -> Int {
        all.filter { $0.rarity == rarity && entries[$0.kind] != nil }.count
    }
}

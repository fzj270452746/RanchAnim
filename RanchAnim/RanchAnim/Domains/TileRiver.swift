//
//  TileRiver.swift
//  Domains / FeedDomain
//
//  牌流（Tile River）。系统按节奏自动生成麻将牌，暂存于一个有上限的“牌盘”里，
//  玩家从中取牌投放到牧栏。对应需求 Step1“生成麻将牌”与底部 TileTray。
//
//  雪天会减慢生成；牌盘满则暂停生成，促使玩家及时投喂。
//

import Foundation

final class TileRiver {

    /// 牌盘容量。
    static let capacity = 7

    private let bus: EventBus
    private var generator = SystemRandomNumberGenerator()

    /// 当前牌盘中的待投放牌。
    private(set) var tray: [MahjongTile]
    /// 距下一张牌生成的剩余游戏内秒。
    private var spawnCooldown: TimeInterval = 0
    /// 基础生成间隔。
    private let baseSpawnInterval: TimeInterval = 1.5

    init(tray: [MahjongTile], bus: EventBus) {
        self.tray = tray
        self.bus = bus
    }

    /// 牌盘是否已满。
    var isFull: Bool { tray.count >= TileRiver.capacity }

    /// 推进牌生成。weather 控制速度。返回本帧是否新增了牌。
    @discardableResult
    func advance(by dt: TimeInterval, weather: WeatherKind) -> Bool {
        guard !isFull else { return false }
        spawnCooldown -= dt
        guard spawnCooldown <= 0 else { return false }
        spawnCooldown = baseSpawnInterval * weather.feedIntervalScalar
        let tile = TileCodex.roll(using: &generator)
        tray.append(tile)
        return true
    }

    /// 取出指定下标的牌（投放到牧栏时调用）。
    @discardableResult
    func take(at index: Int) -> MahjongTile? {
        guard tray.indices.contains(index) else { return nil }
        return tray.remove(at: index)
    }

    /// 取出第一张牌。
    @discardableResult
    func takeFirst() -> MahjongTile? {
        tray.isEmpty ? nil : tray.removeFirst()
    }
}

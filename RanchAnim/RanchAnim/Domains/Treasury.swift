//
//  Treasury.swift
//  Domains / HarvestDomain
//
//  金库。持有金币与宝石余额，并把产出的资源自动售卖换成金币（核心循环 Sell）。
//  余额变化时发布 CoinBalanceChangedEvent / GemBalanceChangedEvent。
//  它不是单例 —— 由 RanchWorld 持有。
//

import Foundation

final class Treasury {

    private let bus: EventBus

    private(set) var coins: Int
    private(set) var gems: Int
    /// 累计赚取金币（统计 / 任务）。
    private(set) var lifetimeCoins: Int

    init(coins: Int, gems: Int, lifetimeCoins: Int, bus: EventBus) {
        self.coins = coins
        self.gems = gems
        self.lifetimeCoins = lifetimeCoins
        self.bus = bus
    }

    /// 自动售卖一份资源。宝石进宝石余额，其余按单价换金币。
    func sell(_ resource: ResourceKind, amount: Int) {
        guard amount > 0 else { return }
        if resource.isPremiumCurrency {
            gems += amount
            bus.emit(GemBalanceChangedEvent(balance: gems))
        } else {
            let earned = resource.unitPrice * amount
            coins += earned
            lifetimeCoins += earned
            bus.emit(CoinBalanceChangedEvent(balance: coins))
        }
    }

    /// 直接入账金币（离线收益 / 任务奖励）。
    func creditCoins(_ amount: Int) {
        guard amount > 0 else { return }
        coins += amount
        lifetimeCoins += amount
        bus.emit(CoinBalanceChangedEvent(balance: coins))
    }

    /// 直接入账宝石（任务奖励 / 稀有事件）。
    func creditGems(_ amount: Int) {
        guard amount > 0 else { return }
        gems += amount
        bus.emit(GemBalanceChangedEvent(balance: gems))
    }

    /// 尝试花费金币。成功返回 true。
    @discardableResult
    func spendCoins(_ amount: Int) -> Bool {
        guard coins >= amount else { return false }
        coins -= amount
        bus.emit(CoinBalanceChangedEvent(balance: coins))
        return true
    }

    /// 尝试花费宝石。
    @discardableResult
    func spendGems(_ amount: Int) -> Bool {
        guard gems >= amount else { return false }
        gems -= amount
        bus.emit(GemBalanceChangedEvent(balance: gems))
        return true
    }
}

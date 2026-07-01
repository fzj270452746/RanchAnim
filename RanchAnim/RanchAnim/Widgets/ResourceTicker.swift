//
//  ResourceTicker.swift
//  Widgets
//
//  顶部资源条。显示金币、宝石、当前天数与天气，并订阅事件实时跳动。
//  纯 UIKit 视图，叠加在 SpriteKit 场景之上。它向世界订阅事件，但不修改世界。
//

import UIKit

final class ResourceTicker: UIView {

    private let coinLabel = UILabel()
    private let gemLabel = UILabel()
    private let dayLabel = UILabel()
    private let weatherLabel = UILabel()
    private let weatherIcon = UIImageView()
    private let codexPill = UILabel()

    private var tokens: [EventToken] = []
    private weak var world: RanchWorld?

    init(world: RanchWorld) {
        self.world = world
        super.init(frame: .zero)
        build()
        bind(to: world)
        refreshAll()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        backgroundColor = UIColor(white: 1, alpha: 0.9)
        layer.cornerRadius = 18
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)

        coinLabel.font = .systemFont(ofSize: 16, weight: .bold)
        gemLabel.font = .systemFont(ofSize: 16, weight: .bold)
        coinLabel.textColor = UIColor(red: 0.78, green: 0.55, blue: 0.1, alpha: 1)
        gemLabel.textColor = UIColor(red: 0.3, green: 0.55, blue: 0.85, alpha: 1)

        let currency = UIStackView(arrangedSubviews: [coinLabel, gemLabel])
        currency.axis = .horizontal
        currency.spacing = 14

        dayLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        dayLabel.textColor = UIColor(white: 0.3, alpha: 1)

        codexPill.font = .systemFont(ofSize: 11, weight: .bold)
        codexPill.textAlignment = .center
        codexPill.textColor = UIColor(white: 0.3, alpha: 1)
        codexPill.backgroundColor = UIColor(white: 0.92, alpha: 1)
        codexPill.layer.cornerRadius = 9
        codexPill.clipsToBounds = true
        codexPill.translatesAutoresizingMaskIntoConstraints = false
        codexPill.setContentHuggingPriority(.required, for: .horizontal)
        codexPill.heightAnchor.constraint(equalToConstant: 18).isActive = true

        weatherIcon.contentMode = .scaleAspectFit
        weatherIcon.tintColor = UIColor(white: 0.35, alpha: 1)
        weatherIcon.translatesAutoresizingMaskIntoConstraints = false
        weatherIcon.widthAnchor.constraint(equalToConstant: 20).isActive = true
        weatherIcon.heightAnchor.constraint(equalToConstant: 20).isActive = true

        weatherLabel.font = .systemFont(ofSize: 12, weight: .medium)
        weatherLabel.textColor = UIColor(white: 0.4, alpha: 1)

        let weatherStack = UIStackView(arrangedSubviews: [weatherIcon, weatherLabel])
        weatherStack.axis = .horizontal
        weatherStack.spacing = 5
        weatherStack.alignment = .center

        let right = UIStackView(arrangedSubviews: [dayLabel, weatherStack])
        right.axis = .vertical
        right.spacing = 2
        right.alignment = .trailing

        let row = UIStackView(arrangedSubviews: [currency, UIView(), codexPill, right])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    private func bind(to world: RanchWorld) {
        tokens.append(world.bus.observe(CoinBalanceChangedEvent.self) { [weak self] ev in
            self?.setCoins(ev.balance)
        })
        tokens.append(world.bus.observe(GemBalanceChangedEvent.self) { [weak self] ev in
            self?.setGems(ev.balance)
        })
        tokens.append(world.bus.observe(WeatherShiftedEvent.self) { [weak self] ev in
            self?.setWeather(ev.weather)
        })
        tokens.append(world.bus.observe(NewRanchDayEvent.self) { [weak self] ev in
            self?.dayLabel.text = "Day \(ev.dayCount)"
        })
        tokens.append(world.bus.observe(CreatureDiscoveredEvent.self) { [weak self] _ in
            self?.refreshCodex()
        })
        tokens.append(world.bus.observe(CodexMilestoneReachedEvent.self) { [weak self] _ in
            self?.refreshCodex()
        })
    }

    func refreshAll() {
        guard let world = world else { return }
        setCoins(world.treasury.coins)
        setGems(world.treasury.gems)
        setWeather(world.climate.current)
        dayLabel.text = "Day \(world.clock.dayCount)"
        refreshCodex()
    }

    /// 刷新图鉴进度药丸：徽章 + 已收集/总数。集齐时高亮金色。
    private func refreshCodex() {
        guard let world = world else { return }
        let discovered = world.pasture.codexEntries.count
        let total = SpeciesCodex.total
        let badge = world.mastery.currentBadgeTier?.badge ?? "🐾"
        codexPill.text = "  \(badge) \(discovered)/\(total)  "
        if discovered >= total {
            codexPill.textColor = .white
            codexPill.backgroundColor = UIColor(red: 0.95, green: 0.74, blue: 0.24, alpha: 1)
        } else if let tint = world.mastery.currentBadgeTier?.tint {
            codexPill.textColor = UIColor(red: tint.0, green: tint.1, blue: tint.2, alpha: 1)
            codexPill.backgroundColor = UIColor(white: 0.93, alpha: 1)
        }
        pulse(codexPill)
    }

    private func setCoins(_ value: Int) {
        coinLabel.text = "🪙 \(Self.format(value))"
        pulse(coinLabel)
    }

    private func setGems(_ value: Int) {
        gemLabel.text = "💎 \(Self.format(value))"
        pulse(gemLabel)
    }

    private func setWeather(_ weather: WeatherKind) {
        weatherIcon.image = UIImage(systemName: weather.symbol)
        weatherLabel.text = weather.title
    }

    private func pulse(_ label: UILabel) {
        UIView.animate(withDuration: 0.12, animations: {
            label.transform = CGAffineTransform(scaleX: 1.12, y: 1.12)
        }, completion: { _ in
            UIView.animate(withDuration: 0.12) { label.transform = .identity }
        })
    }

    static func format(_ value: Int) -> String {
        if value >= 1_000_000 { return String(format: "%.1fM", Double(value)/1_000_000) }
        if value >= 10_000 { return String(format: "%.1fK", Double(value)/1_000) }
        return "\(value)"
    }
}

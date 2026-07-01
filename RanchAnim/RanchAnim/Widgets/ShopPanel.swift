//
//  ShopPanel.swift
//  Widgets
//
//  建造商店面板。需求 Step6 升级牧场：扩地（解锁区域）、解锁动物、提升效率。
//  按区域分组展示可建造的动物及解锁条件，点按购买；并提供区域解锁入口。
//  发现型稀有动物在此显示为“野外发现”，不可购买。
//

import UIKit

final class ShopPanel: SlideOverPanel {

    private weak var world: RanchWorld?
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var tokens: [EventToken] = []

    init(world: RanchWorld) {
        self.world = world
        super.init(title: "🏗  Build & Expand", heightRatio: 0.8)
        buildContent()
        bind()
        reload()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildContent() {
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        contentView.addSubview(scroll)

        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -30),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32),
        ])
    }

    private func bind() {
        guard let world = world else { return }
        tokens.append(world.bus.observe(CoinBalanceChangedEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(GemBalanceChangedEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(HabitatRaisedEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(NewRanchDayEvent.self) { [weak self] _ in self?.reload() })
    }

    private func reload() {
        guard let world = world else { return }
        stack.arrangedSubviews.forEach { $0.removeFromParent2() }

        for region in RanchRegion.allCases {
            let unlocked = world.pasture.isRegionUnlocked(region)
            stack.addArrangedSubview(regionHeader(region, unlocked: unlocked, world: world))
            guard unlocked else { continue }
            for profile in SpeciesCodex.species(in: region) {
                // 发现型稀有动物不在商店出售，但展示为提示条。
                stack.addArrangedSubview(speciesRow(profile, world: world))
            }
        }
    }

    // MARK: - 行视图

    private func regionHeader(_ region: RanchRegion, unlocked: Bool, world: RanchWorld) -> UIView {
        let container = UIView()
        let label = UILabel()
        label.text = "\(region.banner)  \(region.title)"
        label.font = .systemFont(ofSize: 16, weight: .heavy)
        label.textColor = UIColor(white: 0.2, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
        ])

        if !unlocked {
            let btn = makePillButton(title: "Unlock 🪙\(ResourceTicker.format(region.unlockCost))")
            btn.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(btn)
            btn.addAction(for: .touchUpInside) { [weak self] in
                guard let self = self, let world = self.world else { return }
                if world.unlockRegion(region) { self.reload() } else { self.shake(btn) }
            }
            NSLayoutConstraint.activate([
                btn.centerYAnchor.constraint(equalTo: label.centerYAnchor),
                btn.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                label.trailingAnchor.constraint(lessThanOrEqualTo: btn.leadingAnchor, constant: -8),
            ])
        }
        return container
    }

    private func speciesRow(_ profile: SpeciesProfile, world: RanchWorld) -> UIView {
        let row = UIView()
        row.backgroundColor = .white
        row.layer.cornerRadius = 14
        let (rr, rg, rb) = profile.rarity.trimColor
        row.layer.borderColor = UIColor(red: rr, green: rg, blue: rb, alpha: 0.6).cgColor
        row.layer.borderWidth = 1

        let icon = UILabel()
        icon.text = profile.icon
        icon.font = .systemFont(ofSize: 34)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let name = UILabel()
        name.text = profile.displayName
        name.font = .systemFont(ofSize: 15, weight: .bold)
        name.textColor = UIColor(white: 0.15, alpha: 1)

        let desc = UILabel()
        desc.text = "\(profile.appetite.taste) · \(profile.produces.icon)\(profile.produces.label)"
        desc.font = .systemFont(ofSize: 11)
        desc.textColor = UIColor(white: 0.45, alpha: 1)
        desc.numberOfLines = 2

        let textStack = UIStackView(arrangedSubviews: [name, desc])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(icon)
        row.addSubview(textStack)

        // 操作按钮（依解锁规则）。
        let action = buildActionControl(for: profile, world: world, row: row)
        action.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(action)

        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            textStack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            textStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            textStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

            action.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
            action.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            action.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: 8),
        ])
        return row
    }

    private func buildActionControl(for profile: SpeciesProfile, world: RanchWorld, row: UIView) -> UIView {
        // 已拥有：显示“已建”。
        if world.pasture.owns(profile.kind) {
            let owned = makeTag(text: "Owned ✓", color: UIColor(red: 0.3, green: 0.65, blue: 0.35, alpha: 1))
            return owned
        }
        switch profile.unlock {
        case .discovery:
            return makeTag(text: "Found in wild", color: UIColor(white: 0.6, alpha: 1))
        case .fromStart:
            return buyButton(title: "Build", cost: nil, profile: profile)
        case .onDay(let d):
            if world.clock.dayCount >= d {
                return buyButton(title: "Build (Free)", cost: nil, profile: profile)
            } else {
                return makeTag(text: "Day \(d)", color: UIColor(white: 0.6, alpha: 1))
            }
        case .purchase(let coins):
            return buyButton(title: "🪙\(ResourceTicker.format(coins))", cost: nil, profile: profile)
        case .purchaseGems(let gems):
            return buyButton(title: "💎\(gems)", cost: nil, profile: profile)
        }
    }

    private func buyButton(title: String, cost: Int?, profile: SpeciesProfile) -> UIButton {
        let btn = makePillButton(title: title)
        btn.addAction(for: .touchUpInside) { [weak self, weak btn] in
            guard let self = self, let world = self.world else { return }
            if let failure = world.purchaseHabitat(profile.kind) {
                self.toast(failure.message)
                if let btn = btn { self.shake(btn) }
            } else {
                self.reload()
            }
        }
        return btn
    }

    // MARK: - 小组件工厂

    private func makePillButton(title: String) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = UIColor(red: 0.36, green: 0.6, blue: 0.42, alpha: 1)
        btn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
        btn.layer.cornerRadius = 14
        return btn
    }

    private func makeTag(text: String, color: UIColor) -> UILabel {
        let tag = UILabel()
        tag.text = text
        tag.font = .systemFont(ofSize: 12, weight: .semibold)
        tag.textColor = color
        return tag
    }

    private func shake(_ view: UIView) {
        let anim = CAKeyframeAnimation(keyPath: "transform.translation.x")
        anim.values = [-8, 8, -6, 6, -3, 3, 0]
        anim.duration = 0.4
        view.layer.add(anim, forKey: "shake")
    }

    private func toast(_ message: String) {
        let label = PaddedLabel()
        label.text = message
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = UIColor(white: 0.1, alpha: 0.9)
        label.layer.cornerRadius = 14
        label.clipsToBounds = true
        label.alpha = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
            label.bottomAnchor.constraint(equalTo: sheet.bottomAnchor, constant: -40),
        ])
        UIView.animate(withDuration: 0.2, animations: { label.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.0, options: []) { label.alpha = 0 } completion: { _ in
                label.removeFromSuperview()
            }
        }
    }
}

// MARK: - UIKit 小扩展（避免引入第三方）

extension UIControl {
    private final class ActionTrampoline {
        let action: () -> Void
        init(_ action: @escaping () -> Void) { self.action = action }
        @objc func fire() { action() }
    }
    private static var trampolineKey: UInt8 = 0

    /// 用闭包绑定 UIControl 事件（iOS 14 兼容，避免 UIAction 仅限 14+ 的边界问题）。
    ///
    /// 关键：`addTarget` 不持有 target，必须由我们自己保活 trampoline。
    /// 同一个控件可能绑定多个事件（如 dock 按钮的 touchDown/touchUpInside/...），
    /// 因此把所有 trampoline 累积进数组里整体持有，否则后注册的会顶掉先注册的，
    /// 导致主功能闭包被释放、点击毫无反应。
    func addAction(for event: UIControl.Event, _ action: @escaping () -> Void) {
        let trampoline = ActionTrampoline(action)
        addTarget(trampoline, action: #selector(ActionTrampoline.fire), for: event)
        var bag = (objc_getAssociatedObject(self, &UIControl.trampolineKey) as? [ActionTrampoline]) ?? []
        bag.append(trampoline)
        objc_setAssociatedObject(self, &UIControl.trampolineKey, bag, .OBJC_ASSOCIATION_RETAIN)
    }
}

extension UIView {
    func removeFromParent2() {
        if let sv = superview as? UIStackView {
            sv.removeArrangedSubview(self)
        }
        removeFromSuperview()
    }
}

/// 带内边距的标签（用于 toast）。
final class PaddedLabel: UILabel {
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + 28, height: s.height + 16)
    }
}

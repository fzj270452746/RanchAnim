//
//  ConduitPanel.swift
//  Widgets
//
//  物流面板（Logistics）。需求第六节核心差异化玩法的操作入口：
//  展示传送带 / 分流器 / 合流器三个模块的状态与说明，提供安装购买、自动投喂总开关。
//  让“布置线路、优化吞吐”的策略乐趣有处可玩，而非埋在逻辑里。
//
//  复用 SlideOverPanel 基座，风格与商店/图鉴/任务一致。
//

import UIKit

final class ConduitPanel: SlideOverPanel {

    private weak var world: RanchWorld?
    private let stack = UIStackView()
    private var tokens: [EventToken] = []

    init(world: RanchWorld) {
        self.world = world
        super.init(title: "🛤  Logistics", heightRatio: 0.72)
        buildContent()
        bind()
        reload()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildContent() {
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -18),
        ])
    }

    private func bind() {
        guard let world = world else { return }
        tokens.append(world.bus.observe(ConduitModuleInstalledEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(ConduitToggledEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(CoinBalanceChangedEvent.self) { [weak self] _ in self?.reload() })
        tokens.append(world.bus.observe(NewRanchDayEvent.self) { [weak self] _ in self?.reload() })
    }

    private func reload() {
        guard let world = world else { return }
        stack.arrangedSubviews.forEach { $0.removeFromParent2() }

        // 顶部：自动投喂总开关（仅装了传送带后可用）。
        stack.addArrangedSubview(masterToggleRow(world: world))

        // 三个模块卡片。
        for module in ConduitModule.allCases {
            stack.addArrangedSubview(moduleRow(module, world: world))
        }
    }

    // MARK: - 行视图

    private func masterToggleRow(world: RanchWorld) -> UIView {
        let row = cardContainer()
        let title = UILabel()
        title.font = .systemFont(ofSize: 15, weight: .bold)
        title.textColor = UIColor(white: 0.15, alpha: 1)
        title.translatesAutoresizingMaskIntoConstraints = false

        let sub = UILabel()
        sub.font = .systemFont(ofSize: 11)
        sub.textColor = UIColor(white: 0.45, alpha: 1)
        sub.numberOfLines = 2
        sub.translatesAutoresizingMaskIntoConstraints = false

        let toggle = UISwitch()
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.onTintColor = UIColor(red: 0.36, green: 0.6, blue: 0.42, alpha: 1)

        if world.conduit.hasConveyor {
            title.text = "Auto-feed"
            sub.text = world.conduit.isRunning
                ? "Running — tiles flow to animals on their own."
                : "Paused — drag tiles yourself, or switch on."
            toggle.isOn = world.conduit.isActive
            toggle.isEnabled = true
            toggle.addAction(for: .valueChanged) { [weak self, weak toggle] in
                self?.world?.toggleConduit(toggle?.isOn ?? false)
                self?.reload()
            }
        } else {
            title.text = "Auto-feed"
            sub.text = "Unlock the Tile Conveyor below to enable."
            toggle.isOn = false
            toggle.isEnabled = false
        }

        let textStack = UIStackView(arrangedSubviews: [title, sub])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(textStack)
        row.addSubview(toggle)
        NSLayoutConstraint.activate([
            textStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            textStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
            toggle.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            toggle.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -10),
        ])
        return row
    }

    private func moduleRow(_ module: ConduitModule, world: RanchWorld) -> UIView {
        let row = cardContainer()
        let installed = world.conduit.has(module)

        let icon = UILabel()
        icon.text = module.icon
        icon.font = .systemFont(ofSize: 32)
        icon.translatesAutoresizingMaskIntoConstraints = false

        let name = UILabel()
        name.text = module.title
        name.font = .systemFont(ofSize: 15, weight: .bold)
        name.textColor = UIColor(white: 0.15, alpha: 1)

        let blurb = UILabel()
        blurb.text = module.blurb
        blurb.font = .systemFont(ofSize: 11)
        blurb.textColor = UIColor(white: 0.45, alpha: 1)
        blurb.numberOfLines = 2

        let textStack = UIStackView(arrangedSubviews: [name, blurb])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let action = moduleAction(module, world: world, installed: installed)
        action.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(icon)
        row.addSubview(textStack)
        row.addSubview(action)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            textStack.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10),
            textStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            textStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
            action.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
            action.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            action.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: 8),
        ])
        return row
    }

    private func moduleAction(_ module: ConduitModule, world: RanchWorld, installed: Bool) -> UIView {
        if installed {
            return makeTag(text: "Installed ✓", color: UIColor(red: 0.3, green: 0.65, blue: 0.35, alpha: 1))
        }
        switch module.cost {
        case .grantedOnDay(let d):
            if world.clock.dayCount >= d {
                return buyButton(title: "Activate", module: module)
            }
            return makeTag(text: "Day \(d)", color: UIColor(white: 0.6, alpha: 1))
        case .coins(let c):
            return buyButton(title: "🪙\(ResourceTicker.format(c))", module: module)
        }
    }

    private func buyButton(title: String, module: ConduitModule) -> UIButton {
        let btn = makePillButton(title: title)
        btn.addAction(for: .touchUpInside) { [weak self, weak btn] in
            guard let self = self, let world = self.world else { return }
            if let failure = world.installConduit(module) {
                self.toast(failure.message)
                if let btn = btn { self.shake(btn) }
            } else {
                self.reload()
            }
        }
        return btn
    }

    // MARK: - 小组件工厂

    private func cardContainer() -> UIView {
        let v = UIView()
        v.backgroundColor = .white
        v.layer.cornerRadius = 14
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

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

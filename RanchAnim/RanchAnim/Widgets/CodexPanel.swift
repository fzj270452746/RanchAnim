//
//  CodexPanel.swift
//  Widgets
//
//  动物图鉴面板（Animal Book）。需求第九节：记录 Animal Name / Favorite Tile /
//  Production Rate / Discovery Time，并展示收集进度（X / 总数）。
//  已发现的物种点按可打开 SceneKit 3D 橱窗；未发现的显示为剪影。
//

import UIKit

final class CodexPanel: SlideOverPanel {

    private weak var world: RanchWorld?
    private let scroll = UIScrollView()
    private let grid = UIStackView()
    private let masteryCard = UIView()

    /// 点击已发现物种的回调（打开 3D 橱窗）。
    var onInspect: ((SpeciesKind) -> Void)?

    init(world: RanchWorld) {
        self.world = world
        super.init(title: "📖  Animal Book", heightRatio: 0.82)
        buildContent()
        reload()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func buildContent() {
        masteryCard.translatesAutoresizingMaskIntoConstraints = false
        masteryCard.layer.cornerRadius = 16
        contentView.addSubview(masteryCard)

        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = true
        contentView.addSubview(scroll)

        grid.axis = .vertical
        grid.spacing = 10
        grid.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(grid)

        NSLayoutConstraint.activate([
            masteryCard.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            masteryCard.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            masteryCard.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            scroll.topAnchor.constraint(equalTo: masteryCard.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            grid.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 4),
            grid.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            grid.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            grid.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -30),
            grid.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32),
        ])
    }

    private func reload() {
        guard let world = world else { return }
        rebuildMasteryCard(world: world)
        grid.arrangedSubviews.forEach { $0.removeFromParent2() }

        // 每行两个卡片。
        let profiles = SpeciesCodex.all
        var row: UIStackView? = nil
        for (i, profile) in profiles.enumerated() {
            if i % 2 == 0 {
                let r = UIStackView()
                r.axis = .horizontal
                r.spacing = 10
                r.distribution = .fillEqually
                grid.addArrangedSubview(r)
                row = r
            }
            let date = world.pasture.codexEntries[profile.kind]
            row?.addArrangedSubview(card(for: profile, discoveredAt: date))
        }
        // 末行补齐。
        if profiles.count % 2 == 1 {
            let filler = UIView()
            row?.addArrangedSubview(filler)
        }
    }

    // MARK: - 收集大师进度卡（北极星目标）

    private func rebuildMasteryCard(world: RanchWorld) {
        masteryCard.subviews.forEach { $0.removeFromSuperview() }

        let entries = world.pasture.codexEntries
        let discovered = entries.count
        let total = SpeciesCodex.total
        let progress = world.pasture.codexProgress
        let badgeTier = world.mastery.currentBadgeTier
        let complete = discovered >= total

        // 主题色：用已达成的最高档位的色调，未达成任何档位时用中性灰。
        let (tr, tg, tb) = badgeTier?.tint ?? (0.55, 0.6, 0.65)
        let tint = UIColor(red: tr, green: tg, blue: tb, alpha: 1)
        masteryCard.backgroundColor = tint.withAlphaComponent(0.10)
        masteryCard.layer.borderColor = tint.withAlphaComponent(0.5).cgColor
        masteryCard.layer.borderWidth = 1

        // 顶行：标题 + 当前徽章/称号。
        let title = UILabel()
        title.font = .systemFont(ofSize: 15, weight: .heavy)
        title.textColor = UIColor(white: 0.18, alpha: 1)
        if complete {
            title.text = "👑 Codex Complete!"
        } else if let t = badgeTier {
            title.text = "\(t.badge) \(t.title)"
        } else {
            title.text = "🐾 Collection Progress"
        }
        title.translatesAutoresizingMaskIntoConstraints = false

        let countLabel = UILabel()
        countLabel.font = .systemFont(ofSize: 14, weight: .bold)
        countLabel.textColor = tint
        countLabel.text = "\(discovered) / \(total)"
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        // 进度条。
        let track = UIView()
        track.backgroundColor = UIColor(white: 0.85, alpha: 1)
        track.layer.cornerRadius = 5
        track.clipsToBounds = true
        track.translatesAutoresizingMaskIntoConstraints = false

        let fill = UIView()
        fill.backgroundColor = tint
        fill.layer.cornerRadius = 5
        fill.translatesAutoresizingMaskIntoConstraints = false
        track.addSubview(fill)

        // 下一档提示 / 通关语。
        let hint = UILabel()
        hint.font = .systemFont(ofSize: 11, weight: .medium)
        hint.textColor = UIColor(white: 0.45, alpha: 1)
        hint.numberOfLines = 0
        if complete {
            hint.text = "Every animal discovered. You are the Ranch Grandmaster."
        } else if let next = MasteryTier.allCases.sorted().first(where: { progress + 1e-9 < $0.threshold }) {
            let need = max(1, Int(ceil(next.threshold * Double(total))) - discovered)
            hint.text = "Next: \(next.badge) \(next.title) — \(need) more to go (\(Int(next.threshold*100))%)"
        }
        hint.translatesAutoresizingMaskIntoConstraints = false

        // 稀有度分类完成度。
        let breakdown = UILabel()
        breakdown.font = .systemFont(ofSize: 11, weight: .semibold)
        breakdown.textColor = UIColor(white: 0.4, alpha: 1)
        breakdown.text = rarityBreakdown(entries: entries)
        breakdown.translatesAutoresizingMaskIntoConstraints = false

        masteryCard.addSubview(title)
        masteryCard.addSubview(countLabel)
        masteryCard.addSubview(track)
        masteryCard.addSubview(hint)
        masteryCard.addSubview(breakdown)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: masteryCard.topAnchor, constant: 12),
            title.leadingAnchor.constraint(equalTo: masteryCard.leadingAnchor, constant: 14),

            countLabel.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            countLabel.trailingAnchor.constraint(equalTo: masteryCard.trailingAnchor, constant: -14),
            countLabel.leadingAnchor.constraint(greaterThanOrEqualTo: title.trailingAnchor, constant: 8),

            track.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 10),
            track.leadingAnchor.constraint(equalTo: masteryCard.leadingAnchor, constant: 14),
            track.trailingAnchor.constraint(equalTo: masteryCard.trailingAnchor, constant: -14),
            track.heightAnchor.constraint(equalToConstant: 10),

            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor),
            fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.02, CGFloat(progress))),

            hint.topAnchor.constraint(equalTo: track.bottomAnchor, constant: 8),
            hint.leadingAnchor.constraint(equalTo: masteryCard.leadingAnchor, constant: 14),
            hint.trailingAnchor.constraint(equalTo: masteryCard.trailingAnchor, constant: -14),

            breakdown.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 6),
            breakdown.leadingAnchor.constraint(equalTo: masteryCard.leadingAnchor, constant: 14),
            breakdown.trailingAnchor.constraint(equalTo: masteryCard.trailingAnchor, constant: -14),
            breakdown.bottomAnchor.constraint(equalTo: masteryCard.bottomAnchor, constant: -12),
        ])
    }

    private func rarityBreakdown(entries: [SpeciesKind: Date]) -> String {
        let order: [Rarity] = [.common, .rare, .epic, .legendary]
        let parts = order.compactMap { r -> String? in
            let total = SpeciesCodex.total(of: r)
            guard total > 0 else { return nil }
            let got = SpeciesCodex.discovered(of: r, in: entries)
            return "\(r.label) \(got)/\(total)"
        }
        return parts.joined(separator: "  ·  ")
    }

    private func card(for profile: SpeciesProfile, discoveredAt date: Date?) -> UIView {
        let discovered = date != nil
        let card = UIControl()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        let (rr, rg, rb) = profile.rarity.trimColor
        card.layer.borderColor = UIColor(red: rr, green: rg, blue: rb, alpha: discovered ? 0.8 : 0.25).cgColor
        card.layer.borderWidth = profile.isRare ? 2 : 1
        card.translatesAutoresizingMaskIntoConstraints = false
        card.heightAnchor.constraint(equalToConstant: 132).isActive = true

        let icon = UILabel()
        icon.text = discovered ? profile.icon : "❓"
        icon.font = .systemFont(ofSize: 44)
        icon.textAlignment = .center
        if !discovered { icon.alpha = 0.4 }

        let name = UILabel()
        name.text = discovered ? profile.displayName : "????"
        name.font = .systemFont(ofSize: 14, weight: .bold)
        name.textColor = UIColor(white: 0.15, alpha: 1)
        name.textAlignment = .center

        let detail = UILabel()
        detail.numberOfLines = 2
        detail.textAlignment = .center
        detail.font = .systemFont(ofSize: 10)
        detail.textColor = UIColor(white: 0.5, alpha: 1)
        if discovered {
            let rate = String(format: "%.1f/min", 60.0 / profile.baseInterval * Double(profile.yieldAmount))
            detail.text = "\(profile.produces.icon) \(rate)\n\(profile.rarity.label)"
        } else {
            detail.text = profile.rarity.label
        }

        let stack = UIStackView(arrangedSubviews: [icon, name, detail])
        stack.axis = .vertical
        stack.spacing = 3
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.isUserInteractionEnabled = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
        ])

        if discovered {
            card.addAction(for: .touchUpInside) { [weak self] in
                self?.onInspect?(profile.kind)
            }
        }
        return card
    }
}

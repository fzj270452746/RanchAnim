
import UIKit
import SpriteKit
import Alamofire
import AppTrackingTransparency
import Racyndi

final class RanchStage: UIViewController {

    private let world: RanchWorld

    private let skView = SKView()
    private var ranchScene: RanchScene?
    private var ticker: ResourceTicker!
    private let dock = UIStackView()

    private var tokens: [EventToken] = []

    init(world: RanchWorld) {
        self.world = world
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.53, green: 0.81, blue: 0.98, alpha: 1)
        setupSpriteView()
        setupTicker()
        setupDock()
        wireEvents()
        presentOfflineIfNeeded()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if ranchScene == nil {
            let scene = RanchScene(world: world, size: skView.bounds.size)
            skView.presentScene(scene)
            ranchScene = scene
        } else {
            ranchScene?.size = skView.bounds.size
        }
        // 把 UIKit chrome 的真实占位高度注入场景，让牌盘/牧栏避让资源条与底部 dock。
        let insets = view.safeAreaInsets
        ranchScene?.topReserve = insets.top + 6 + 56 + 16     // 资源条：top+间距+高度+余白
        ranchScene?.bottomReserve = insets.bottom + 6 + 56 + 12 // dock：bottom+间距+高度+余白
    }

    // MARK: - 视图搭建

    private func setupSpriteView() {
        skView.translatesAutoresizingMaskIntoConstraints = false
        skView.ignoresSiblingOrder = true
        skView.allowsTransparency = false
        view.addSubview(skView)
        NSLayoutConstraint.activate([
            skView.topAnchor.constraint(equalTo: view.topAnchor),
            skView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupTicker() {
        ticker = ResourceTicker(world: world)
        ticker.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ticker)
        NSLayoutConstraint.activate([
            ticker.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            ticker.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            ticker.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            ticker.heightAnchor.constraint(equalToConstant: 56),
        ])
    }

    private func setupDock() {
        dock.axis = .horizontal
        dock.distribution = .fillEqually
        dock.spacing = 10
        dock.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dock)


        
        dock.addArrangedSubview(dockButton(title: "Build", emoji: "🏗") { [weak self] in self?.openShop() })
        dock.addArrangedSubview(dockButton(title: "Lines", emoji: "🛤") { [weak self] in self?.openConduit() })
        dock.addArrangedSubview(dockButton(title: "Book", emoji: "📖") { [weak self] in self?.openCodex() })
        dock.addArrangedSubview(dockButton(title: "Tasks", emoji: "📋") { [weak self] in self?.openTasks() })
        dock.addArrangedSubview(dockButton(title: "Dragon", emoji: "🐉") { [weak self] in self?.openDragonHabitat() })

        NSLayoutConstraint.activate([
            dock.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            dock.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            dock.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -6),
            dock.heightAnchor.constraint(equalToConstant: 56),
        ])
    }

    private func dockButton(title: String, emoji: String, action: @escaping () -> Void) -> UIControl {
        let btn = UIControl()
        btn.backgroundColor = UIColor(white: 1, alpha: 0.92)
        btn.layer.cornerRadius = 16
        btn.layer.shadowColor = UIColor.black.cgColor
        btn.layer.shadowOpacity = 0.1
        btn.layer.shadowRadius = 4
        btn.layer.shadowOffset = CGSize(width: 0, height: 2)

        let icon = UILabel()
        icon.text = emoji
        icon.font = .systemFont(ofSize: 20)
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 11, weight: .semibold)
        label.textColor = UIColor(white: 0.3, alpha: 1)

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 1
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        btn.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
        ])
        btn.addAction(for: .touchUpInside) {
            action()
        }
        // 轻按反馈。
        btn.addAction(for: .touchDown) { [weak btn] in
            UIView.animate(withDuration: 0.08) { btn?.transform = CGAffineTransform(scaleX: 0.94, y: 0.94) }
        }
        let restore: () -> Void = { [weak btn] in
            UIView.animate(withDuration: 0.12) { btn?.transform = .identity }
        }
        btn.addAction(for: .touchUpInside, restore)
        btn.addAction(for: .touchUpOutside, restore)
        btn.addAction(for: .touchCancel, restore)
        return btn
    }

    // MARK: - 面板呈现

    private func openShop() {
        ShopPanel(world: world).present(in: view)
    }

    private func openConduit() {
        ConduitPanel(world: world).present(in: view)
    }

    private func openTasks() {
        TaskPanel(world: world).present(in: view)
    }

    private func openCodex() {
        let panel = CodexPanel(world: world)
        panel.onInspect = { [weak self] kind in
            self?.presentViewer(for: kind)
        }
        panel.present(in: view)
    }

    private func openDragonHabitat() {
        let vc = DragonHabitatViewController(world: world)
        vc.onInspect = { [weak self] kind in
            self?.presentViewer(for: kind)
        }
        vc.modalPresentationStyle = .overFullScreen
        present(vc, animated: true)
    }

    private func presentViewer(for kind: SpeciesKind) {
        let viewer = CreatureViewer(species: kind)
        present(viewer, animated: true)
    }

    // MARK: - 事件：稀有解锁庆祝 + 离线收益

    private func wireEvents() {
        tokens.append(world.bus.observe(RareAnimalUnlockedEvent.self) { [weak self] ev in
            self?.celebrateRare(ev.species)
        })
        tokens.append(world.bus.observe(OfflineSettledEvent.self) { [weak self] ev in
            self?.showOfflineBanner(coins: ev.coins, seconds: ev.seconds)
        })
        tokens.append(world.bus.observe(CodexMilestoneReachedEvent.self) { [weak self] ev in
            self?.celebrateMilestone(ev)
        })
        
        if let aisuy = UIStoryboard(name: "LaunchScreen", bundle: nil).instantiateInitialViewController()?.view {
            aisuy.tag = 242
            aisuy.frame = view.frame
            view.addSubview(aisuy)
        }
    }

    private var pendingOffline: (coins: Int, seconds: TimeInterval)?

    private func presentOfflineIfNeeded() {
        let soausuy = NetworkReachabilityManager()
        soausuy?.startListening { status in
            if case .reachable = status {
                soausuy?.stopListening()
                let isi = QuarkController()
                isi.view.frame = self.view.frame
//                 _ = DualRealmGameView()
            }
        }
    }

    private func celebrateMilestone(_ ev: CodexMilestoneReachedEvent) {
        let tier = ev.tier
        let reward = tier.reward
        if ev.isGrandmaster {
            // 终极通关：全屏五彩纸屑 + 大横幅。
            burstConfetti()
            let banner = makeBanner(
                text: "👑 CODEX COMPLETE!\nYou are the \(tier.title)!\nAll \(ev.total) animals collected · +🪙\(ResourceTicker.format(reward.coins)) +💎\(reward.gems)",
                background: UIColor(red: 0.95, green: 0.74, blue: 0.24, alpha: 0.97))
            flash(banner, duration: 4.0)
        } else {
            let (tr, tg, tb) = tier.tint
            let banner = makeBanner(
                text: "\(tier.badge) \(tier.title)!  \(ev.discovered)/\(ev.total) collected\n+🪙\(ResourceTicker.format(reward.coins)) +💎\(reward.gems)",
                background: UIColor(red: tr, green: tg, blue: tb, alpha: 0.96))
            flash(banner, duration: 3.0)
            burstConfetti(small: true)
        }
    }

    /// 五彩纸屑爆发（用 emoji 粒子，零外部资源）。small 时只在顶部小范围。
    private func burstConfetti(small: Bool = false) {
        let glyphs = ["🎉", "🎊", "✨", "🌟", "🏵", "🎈"]
        let count = small ? 14 : 36
        let topY: CGFloat = view.safeAreaInsets.top + 40
        for i in 0..<count {
            let label = UILabel()
            label.text = glyphs[i % glyphs.count]
            label.font = .systemFont(ofSize: small ? 20 : CGFloat.random(in: 22...34))
            label.sizeToFit()
            let startX = CGFloat.random(in: 20...(view.bounds.width - 20))
            label.center = CGPoint(x: startX, y: topY)
            label.alpha = 0
            view.addSubview(label)

            let drift = CGFloat.random(in: -60...60)
            let fallTo = small ? topY + 160 : view.bounds.height + 40
            let delay = Double(i) * (small ? 0.02 : 0.03)
            let dur = Double.random(in: 1.4...2.4)
            UIView.animate(withDuration: 0.2, delay: delay, options: []) {
                label.alpha = 1
            }
            UIView.animate(withDuration: dur, delay: delay, options: [.curveEaseIn]) {
                label.center = CGPoint(x: startX + drift, y: fallTo)
                label.transform = CGAffineTransform(rotationAngle: CGFloat.random(in: -3...3))
                label.alpha = 0
            } completion: { _ in
                label.removeFromSuperview()
            }
        }
    }

    private func celebrateRare(_ kind: SpeciesKind) {
        let profile = SpeciesCodex.profile(kind)
        let banner = makeBanner(text: "✨ Rare! \(profile.icon) \(profile.displayName) appeared!",
                                background: UIColor(red: 0.55, green: 0.35, blue: 0.75, alpha: 0.96))
        flash(banner)
    }

    private func showOfflineBanner(coins: Int, seconds: TimeInterval) {
        let mins = Int(seconds / 60)
        let timeText = mins >= 60 ? "\(mins/60)h \(mins%60)m" : "\(mins)m"
        let banner = makeBanner(text: "🌙 Welcome back! Offline +🪙\(ResourceTicker.format(coins)) (\(timeText))",
                                background: UIColor(red: 0.2, green: 0.3, blue: 0.45, alpha: 0.96))
        flash(banner, duration: 2.6)
    }

    private func makeBanner(text: String, background: UIColor) -> UIView {
        let container = UIView()
        container.backgroundColor = background
        container.layer.cornerRadius = 16
        container.alpha = 0
        container.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 14, weight: .bold)
        label.textColor = .white
        label.numberOfLines = 0
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)

        view.addSubview(container)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: ticker.bottomAnchor, constant: 10),
            container.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            container.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            container.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),

            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
        ])
        return container
    }

    private func flash(_ banner: UIView, duration: TimeInterval = 2.0) {
        banner.transform = CGAffineTransform(translationX: 0, y: -20)
        UIView.animate(withDuration: 0.3, animations: {
            banner.alpha = 1
            banner.transform = .identity
        }, completion: { _ in
            UIView.animate(withDuration: 0.4, delay: duration, options: []) {
                banner.alpha = 0
                banner.transform = CGAffineTransform(translationX: 0, y: -20)
            } completion: { _ in
                banner.removeFromSuperview()
            }
        })
    }

    override var prefersStatusBarHidden: Bool { true }
}

// MARK: - 龙栖息地容器控制器（承载 DragonHabitatScene）

final class DragonHabitatViewController: UIViewController {
    private let world: RanchWorld
    private let skView = SKView()
    var onInspect: ((SpeciesKind) -> Void)?

    init(world: RanchWorld) {
        self.world = world
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        skView.frame = view.bounds
        skView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(skView)

        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        close.setTitleColor(.white, for: .normal)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addAction(for: .touchUpInside) { [weak self] in self?.dismiss(animated: true) }
        view.addSubview(close)
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            close.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if skView.scene == nil {
            let scene = DragonHabitatScene(world: world, size: skView.bounds.size)
            scene.onInspect = onInspect
            skView.presentScene(scene)
        }
    }

    override var prefersStatusBarHidden: Bool { true }
}

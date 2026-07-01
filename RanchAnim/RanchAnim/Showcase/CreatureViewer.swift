//
//  CreatureViewer.swift
//  Showcase
//
//  SceneKit 展示橱窗。需求第十五节：SceneKit 仅负责 3D 展示动物（旋转、动画、出场），
//  不参与核心逻辑 —— 形成 “SpriteKit 玩法层 + SceneKit 橱窗层” 的双层结构。
//
//  实现：不依赖任何外部 3D 资源。用程序化几何搭建一个旋转基座 + 动物“立牌”
//  （把 Emoji 渲染成贴图贴在面片上），配合灯光、轨道相机、漂浮粒子，呈现展示橱窗效果。
//

import UIKit
import SceneKit

/// 3D 动物橱窗控制器。传入物种即可展示其旋转立牌。
final class CreatureViewer: UIViewController {

    private let species: SpeciesKind
    private let sceneView = SCNView()
    private var billboardNode: SCNNode?

    init(species: SpeciesKind) {
        self.species = species
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureSceneView()
        buildScene()
        addChrome()
    }

    private func configureSceneView() {
        sceneView.frame = view.bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.backgroundColor = .clear
        sceneView.allowsCameraControl = true       // 玩家可手动转动观察
        sceneView.antialiasingMode = .multisampling4X
        sceneView.preferredFramesPerSecond = 60
        view.addSubview(sceneView)
    }

    private func buildScene() {
        let scene = SCNScene()
        sceneView.scene = scene
        let profile = SpeciesCodex.profile(species)

        // 渐变天幕背景。
        scene.background.contents = gradientBackdrop(for: profile.rarity)

        // 基座（圆柱）。
        let pedestal = SCNCylinder(radius: 1.4, height: 0.35)
        pedestal.firstMaterial?.diffuse.contents = UIColor(white: 0.9, alpha: 1)
        pedestal.firstMaterial?.metalness.contents = 0.3
        let pedestalNode = SCNNode(geometry: pedestal)
        pedestalNode.position = SCNVector3(0, -1.2, 0)
        scene.rootNode.addChildNode(pedestalNode)

        // 动物立牌：把 Emoji 画成贴图贴到一个双面平面上。
        let plane = SCNPlane(width: 2.2, height: 2.2)
        plane.firstMaterial?.diffuse.contents = emojiTexture(profile.icon)
        plane.firstMaterial?.isDoubleSided = true
        plane.firstMaterial?.transparencyMode = .aOne
        let billboard = SCNNode(geometry: plane)
        billboard.position = SCNVector3(0, 0.2, 0)
        scene.rootNode.addChildNode(billboard)
        self.billboardNode = billboard

        // 出场：从下方升起 + 持续旋转（仅展示动画）。
        billboard.position.y = -1.0
        billboard.opacity = 0
        let rise = SCNAction.group([
            SCNAction.move(to: SCNVector3(0, 0.2, 0), duration: 0.8),
            SCNAction.fadeIn(duration: 0.8)
        ])
        rise.timingMode = .easeOut
        let spin = SCNAction.repeatForever(
            SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 6)
        )
        billboard.runAction(SCNAction.sequence([rise, spin]))

        // 基座反向缓转，增加层次。
        pedestalNode.runAction(SCNAction.repeatForever(
            SCNAction.rotateBy(x: 0, y: -.pi * 2, z: 0, duration: 14)))

        // 灯光。
        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .omni
        key.light?.intensity = 900
        key.position = SCNVector3(3, 4, 5)
        scene.rootNode.addChildNode(key)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 350
        scene.rootNode.addChildNode(ambient)

        // 相机。
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(0, 0.4, 6.2)
        scene.rootNode.addChildNode(camera)

        // 漂浮光点粒子（稀有动物更华丽）。
        if profile.isRare {
            scene.rootNode.addParticleSystem(makeSparkles())
        }
    }

    // MARK: - 贴图与背景

    /// 把 Emoji 渲染为带透明通道的 UIImage 作为贴图。
    private func emojiTexture(_ emoji: String) -> UIImage {
        let side: CGFloat = 512
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { _ in
            let font = UIFont.systemFont(ofSize: side * 0.72)
            let attr: [NSAttributedString.Key: Any] = [.font: font]
            let str = NSAttributedString(string: emoji, attributes: attr)
            let size = str.size()
            str.draw(at: CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2))
        }
    }

    /// 依稀有度生成渐变背景图。
    private func gradientBackdrop(for rarity: Rarity) -> UIImage {
        let size = CGSize(width: 32, height: 64)
        let renderer = UIGraphicsImageRenderer(size: size)
        let (r, g, b) = rarity.trimColor
        return renderer.image { ctx in
            let colors = [
                UIColor(red: r * 0.4, green: g * 0.4, blue: b * 0.4, alpha: 1).cgColor,
                UIColor(red: 0.05, green: 0.06, blue: 0.10, alpha: 1).cgColor
            ]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors as CFArray, locations: [0, 1])!
            ctx.cgContext.drawLinearGradient(gradient,
                                             start: CGPoint(x: 0, y: 0),
                                             end: CGPoint(x: 0, y: size.height),
                                             options: [])
        }
    }

    private func makeSparkles() -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.birthRate = 36
        ps.particleLifeSpan = 3
        ps.particleSize = 0.05
        ps.particleColor = UIColor(white: 1, alpha: 0.9)
        ps.emitterShape = SCNSphere(radius: 2.4)
        ps.particleVelocity = 0.3
        ps.acceleration = SCNVector3(0, 0.2, 0)
        ps.isAffectedByGravity = false
        ps.blendMode = .additive
        return ps
    }

    // MARK: - UI 装饰（信息卡 + 关闭）

    private func addChrome() {
        let profile = SpeciesCodex.profile(species)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor(white: 0, alpha: 0.45)
        card.layer.cornerRadius = 18
        view.addSubview(card)

        let name = UILabel()
        name.text = "\(profile.icon)  \(profile.displayName)"
        name.font = .systemFont(ofSize: 22, weight: .bold)
        name.textColor = .white

        let rarity = UILabel()
        rarity.text = profile.rarity.label.uppercased()
        rarity.font = .systemFont(ofSize: 12, weight: .heavy)
        let (rr, rg, rb) = profile.rarity.trimColor
        rarity.textColor = UIColor(red: rr, green: rg, blue: rb, alpha: 1)

        let lore = UILabel()
        lore.text = profile.lore
        lore.font = .systemFont(ofSize: 14)
        lore.textColor = UIColor(white: 0.85, alpha: 1)
        lore.numberOfLines = 0

        let taste = UILabel()
        taste.text = "🍽 \(profile.appetite.taste)   ·   Produces \(profile.produces.icon) \(profile.produces.label)"
        taste.font = .systemFont(ofSize: 13, weight: .medium)
        taste.textColor = UIColor(white: 0.92, alpha: 1)
        taste.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [name, rarity, lore, taste])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        close.tintColor = .white
        close.setTitleColor(.white, for: .normal)
        close.translatesAutoresizingMaskIntoConstraints = false
        close.addTarget(self, action: #selector(dismissViewer), for: .touchUpInside)
        view.addSubview(close)

        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -18),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),

            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            close.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    @objc private func dismissViewer() {
        dismiss(animated: true)
    }
}

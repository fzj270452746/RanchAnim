//
//  DragonHabitatScene.swift
//  Scenes
//
//  龙栖息地特殊场景。需求第十四节 Day14 解锁 Dragon Habitat，并在目录中单列。
//  这是一个氛围化的传说动物展厅（SpriteKit），区别于日常牧场：
//  暗色火山天幕、漂浮余烬、聚光基座，居中展示金龙/龙凤，点按可进入 SceneKit 3D 橱窗。
//
//  它读取世界中已解锁的传说物种；不参与核心经济逻辑。
//

import SpriteKit

final class DragonHabitatScene: SKScene {

    private let world: RanchWorld
    /// 点击传说动物时回调（由上层弹出 SceneKit 橱窗）。
    var onInspect: ((SpeciesKind) -> Void)?

    private var pedestals: [(node: SKNode, species: SpeciesKind)] = []

    init(world: RanchWorld, size: CGSize) {
        self.world = world
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0, y: 0)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        buildBackdrop()
        buildEmbers()
        layoutLegends()
    }

    private func buildBackdrop() {
        let bg = SKSpriteNode(texture: SKTexture(gradientTop: (0.18, 0.06, 0.10),
                                                 bottom: (0.42, 0.14, 0.06),
                                                 size: CGSize(width: 8, height: 256)))
        bg.size = size
        bg.position = CGPoint(x: size.width/2, y: size.height/2)
        bg.zPosition = -10
        addChild(bg)

        let title = SKLabelNode(text: "🐉  Dragon Habitat")
        title.fontName = "AvenirNext-Heavy"
        title.fontSize = 24
        title.fontColor = UIColor(red: 1, green: 0.85, blue: 0.5, alpha: 1)
        title.position = CGPoint(x: size.width/2, y: size.height - 80)
        addChild(title)

        let sub = SKLabelNode(text: "Where legends roost. Tap to inspect.")
        sub.fontName = "AvenirNext-Medium"
        sub.fontSize = 13
        sub.fontColor = UIColor(white: 0.85, alpha: 0.8)
        sub.position = CGPoint(x: size.width/2, y: size.height - 104)
        addChild(sub)
    }

    private func buildEmbers() {
        let ember = SKEmitterNode()
        ember.particleTexture = SKTexture.solidCircle(radius: 4)
        ember.particleBirthRate = 18
        ember.particleLifetime = 6
        ember.particlePositionRange = CGVector(dx: size.width, dy: 0)
        ember.position = CGPoint(x: size.width/2, y: -10)
        ember.particleSpeed = 40
        ember.particleSpeedRange = 20
        ember.emissionAngle = .pi/2
        ember.particleAlpha = 0.7
        ember.particleAlphaSpeed = -0.12
        ember.particleScale = 0.2
        ember.particleScaleRange = 0.15
        ember.particleColor = UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1)
        ember.particleColorBlendFactor = 1
        ember.particleBlendMode = .add
        ember.zPosition = -5
        addChild(ember)
    }

    private func layoutLegends() {
        pedestals.forEach { $0.node.removeFromParent() }
        pedestals.removeAll()

        // 传说/史诗中已解锁（图鉴登记过）的物种。
        let legends = SpeciesCodex.all.filter {
            ($0.rarity == .legendary || $0.rarity == .epic) &&
            world.pasture.codexEntries[$0.kind] != nil
        }

        let placeholders = legends.isEmpty
        let display: [SpeciesProfile] = placeholders
            ? [SpeciesCodex.profile(.goldenDragon)]   // 未解锁时展示剪影
            : legends

        let count = display.count
        let spacing = size.width / CGFloat(count + 1)
        for (i, profile) in display.enumerated() {
            let holder = SKNode()
            holder.position = CGPoint(x: spacing * CGFloat(i + 1), y: size.height * 0.45)
            addChild(holder)

            // 聚光基座。
            let halo = SKShapeNode(circleOfRadius: 60)
            halo.fillColor = UIColor(red: 1, green: 0.8, blue: 0.4, alpha: 0.12)
            halo.strokeColor = .clear
            holder.addChild(halo)
            halo.run(.repeatForever(.sequence([
                .fadeAlpha(to: 0.22, duration: 1.4),
                .fadeAlpha(to: 0.10, duration: 1.4)
            ])))

            let creature = SKLabelNode(text: placeholders ? "❓" : profile.icon)
            creature.fontSize = 80
            creature.verticalAlignmentMode = .center
            if placeholders { creature.alpha = 0.35 }
            holder.addChild(creature)
            creature.run(.repeatForever(.sequence([
                .moveBy(x: 0, y: 14, duration: 1.6),
                .moveBy(x: 0, y: -14, duration: 1.6)
            ])))

            let label = SKLabelNode(text: placeholders ? "Locked" : profile.displayName)
            label.fontName = "AvenirNext-DemiBold"
            label.fontSize = 14
            label.fontColor = .white
            label.position = CGPoint(x: 0, y: -78)
            holder.addChild(label)

            if !placeholders { pedestals.append((holder, profile.kind)) }
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard children.count > 0 else { return }
        layoutLegends()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let p = touches.first?.location(in: self) else { return }
        for entry in pedestals {
            if entry.node.calculateAccumulatedFrame().insetBy(dx: -30, dy: -30).contains(p) {
                onInspect?(entry.species)
                return
            }
        }
    }
}

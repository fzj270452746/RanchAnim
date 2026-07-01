//
//  HabitatNode.swift
//  Scenes
//
//  单个牧栏的 SpriteKit 可视化节点。绑定一个 CreatureEntity，按帧从其组件读取状态并渲染：
//  - 动物 Emoji（随情绪做呼吸/跳动）
//  - 喂养通道：投放的牌从上方滑向动物（Feed Lane）
//  - 情绪表情气泡
//  - 生产时弹出资源图标
//
//  节点只“读”实体状态来渲染；不改写游戏逻辑（逻辑在 Systems 中）。
//

import SpriteKit

final class HabitatNode: SKNode {

    let entity: CreatureEntity
    private(set) var cardSize: CGSize

    private let card = SKShapeNode()
    private let creatureLabel = SKLabelNode()
    private let moodLabel = SKLabelNode()
    private let nameLabel = SKLabelNode()
    private let laneNode = SKNode()
    private let satisfactionBar = SKShapeNode()
    private var satisfactionFill = SKShapeNode()

    /// 通道内牌精灵：tile 与其可视节点。
    private var laneTileNodes: [TileChip] = []

    init(entity: CreatureEntity, size: CGSize) {
        self.entity = entity
        self.cardSize = size
        super.init()
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        let profile = entity.profile

        // 卡片底板。
        card.path = CGPath(roundedRect: CGRect(x: -cardSize.width/2, y: -cardSize.height/2,
                                               width: cardSize.width, height: cardSize.height),
                           cornerWidth: 16, cornerHeight: 16, transform: nil)
        let (sr, sg, sb) = profile.appetite.tintColor
        card.fillColor = UIColor(red: sr, green: sg, blue: sb, alpha: 0.16)
        let (rr, rg, rb) = profile.rarity.trimColor
        card.strokeColor = UIColor(red: rr, green: rg, blue: rb, alpha: 0.9)
        card.lineWidth = profile.isRare ? 3 : 1.5
        addChild(card)

        // 喂养通道背景（从顶部到动物的竖直轨道）。
        let laneRect = CGRect(x: -cardSize.width*0.16, y: -cardSize.height*0.1,
                              width: cardSize.width*0.32, height: cardSize.height*0.52)
        let laneBG = SKShapeNode(rect: laneRect, cornerRadius: 8)
        laneBG.fillColor = UIColor(white: 1, alpha: 0.14)
        laneBG.strokeColor = .clear
        addChild(laneBG)
        addChild(laneNode)

        // 动物本体（卡片下部）。
        creatureLabel.text = profile.icon
        creatureLabel.fontSize = cardSize.height * 0.28
        creatureLabel.verticalAlignmentMode = .center
        creatureLabel.horizontalAlignmentMode = .center
        creatureLabel.position = CGPoint(x: 0, y: -cardSize.height*0.26)
        addChild(creatureLabel)
        idleBreathing()

        // 情绪气泡（动物右上）。
        moodLabel.text = entity.moodState.mood.face
        moodLabel.fontSize = cardSize.height * 0.13
        moodLabel.verticalAlignmentMode = .center
        moodLabel.position = CGPoint(x: cardSize.width*0.16, y: -cardSize.height*0.12)
        addChild(moodLabel)

        // 物种名。
        nameLabel.text = profile.displayName
        nameLabel.fontName = "AvenirNext-DemiBold"
        nameLabel.fontSize = cardSize.height * 0.085
        nameLabel.fontColor = UIColor(white: 0.15, alpha: 1)
        nameLabel.verticalAlignmentMode = .top
        nameLabel.position = CGPoint(x: 0, y: cardSize.height*0.46)
        addChild(nameLabel)

        // 满意度条（底部）。
        let barW = cardSize.width * 0.7
        let barRect = CGRect(x: -barW/2, y: -cardSize.height*0.46, width: barW, height: 6)
        satisfactionBar.path = CGPath(roundedRect: barRect, cornerWidth: 3, cornerHeight: 3, transform: nil)
        satisfactionBar.fillColor = UIColor(white: 0, alpha: 0.12)
        satisfactionBar.strokeColor = .clear
        addChild(satisfactionBar)

        satisfactionFill = SKShapeNode()
        satisfactionFill.strokeColor = .clear
        satisfactionFill.fillColor = UIColor(red: 0.36, green: 0.78, blue: 0.42, alpha: 1)
        addChild(satisfactionFill)
        updateSatisfactionBar()
    }

    // MARK: - 每帧刷新

    func refresh() {
        // 情绪表情。
        if moodLabel.text != entity.moodState.mood.face {
            moodLabel.text = entity.moodState.mood.face
            popMood()
        }
        updateLane()
        updateSatisfactionBar()
        // 睡眠时压暗动物。
        creatureLabel.alpha = (entity.moodState.mood == .sleeping) ? 0.5 : 1.0
    }

    private func updateSatisfactionBar() {
        let barW = cardSize.width * 0.7
        let w = max(0.01, CGFloat(entity.moodState.satisfaction) * barW)
        let rect = CGRect(x: -barW/2, y: -cardSize.height*0.46, width: w, height: 6)
        satisfactionFill.path = CGPath(roundedRect: rect, cornerWidth: 3, cornerHeight: 3, transform: nil)
        // 颜色随满意度。
        let s = CGFloat(entity.moodState.satisfaction)
        let red: CGFloat = (1 - s) * 0.85 + 0.15
        let green: CGFloat = s * 0.7 + 0.25
        satisfactionFill.fillColor = UIColor(red: red, green: green, blue: 0.30, alpha: 1)
    }

    /// 让通道内的牌精灵数量与实体 lane 对齐，并按移动进度定位队首牌。
    private func updateLane() {
        let lane = entity.lane
        let chipSize = CGSize(width: cardSize.width * 0.22, height: cardSize.height * 0.20)
        // 增补/移除可视牌。
        while laneTileNodes.count < lane.count {
            let t = TileChip(size: chipSize)
            laneNode.addChild(t)
            laneTileNodes.append(t)
        }
        while laneTileNodes.count > lane.count {
            laneTileNodes.removeLast().removeFromParent()
        }
        // 布局：从通道顶端向动物方向排队；队首随 advance 前进。
        let topY = cardSize.height*0.4
        let animalY = -cardSize.height*0.16
        let step = cardSize.height * 0.12
        for (i, tile) in lane.enumerated() {
            let node = laneTileNodes[i]
            node.apply(tile)
            if i == 0 {
                let adv = CGFloat(entity.movement.advance)
                node.position = CGPoint(x: 0, y: topY - (topY - animalY) * adv)
            } else {
                node.position = CGPoint(x: 0, y: topY - CGFloat(i) * step)
            }
        }
    }

    // MARK: - 动效

    private func idleBreathing() {
        let up = SKAction.scale(to: 1.06, duration: 1.1)
        up.timingMode = .easeInEaseOut
        let down = SKAction.scale(to: 1.0, duration: 1.1)
        down.timingMode = .easeInEaseOut
        creatureLabel.run(.repeatForever(.sequence([up, down])))
    }

    private func popMood() {
        moodLabel.removeAllActions()
        moodLabel.setScale(0.6)
        moodLabel.run(.sequence([.scale(to: 1.2, duration: 0.12), .scale(to: 1.0, duration: 0.1)]))
    }

    /// 生产时调用：弹出资源图标向上飘散。
    func celebrateYield(_ resource: ResourceKind, amount: Int) {
        let pop = SKLabelNode(text: "+\(amount) \(resource.icon)")
        pop.fontName = "AvenirNext-Bold"
        pop.fontSize = cardSize.height * 0.11
        pop.fontColor = UIColor(white: 0.1, alpha: 1)
        pop.position = CGPoint(x: cardSize.width*0.2, y: -cardSize.height*0.1)
        addChild(pop)
        pop.run(.sequence([
            .group([.moveBy(x: 0, y: cardSize.height*0.3, duration: 0.9),
                    .fadeOut(withDuration: 0.9)]),
            .removeFromParent()
        ]))
        // 动物轻跳。
        creatureLabel.removeAllActions()
        creatureLabel.run(.sequence([
            .scale(to: 1.18, duration: 0.1),
            .scale(to: 1.0, duration: 0.12)
        ])) { [weak self] in self?.idleBreathing() }
    }

    /// 命中喜好时调用：动物头顶冒爱心。
    func celebratePreferred() {
        let heart = SKLabelNode(text: "💛")
        heart.fontSize = cardSize.height * 0.12
        heart.position = CGPoint(x: 0, y: 0)
        addChild(heart)
        heart.run(.sequence([
            .group([.moveBy(x: 0, y: cardSize.height*0.25, duration: 0.7),
                    .fadeOut(withDuration: 0.7)]),
            .removeFromParent()
        ]))
    }
}

// MARK: - 小工具：把领域里的色调元组转为可读访问

private extension Appetite {
    /// 依胃口主花色给卡片着色；组合/任意牌用中性色。
    var tintColor: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .suit(let s):              return s.tint
        case .suitStreak(let s, _):     return s.tint
        case .suitCombo(let a, _):      return a.tint
        case .identicalRun, .sequence:  return (0.55, 0.5, 0.7)
        case .anything:                 return (0.6, 0.6, 0.6)
        }
    }
}

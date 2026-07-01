//
//  RanchScene.swift
//  Scenes
//
//  牧场主场景（SpriteKit 玩法层）。承载：
//  - 天气天空背景（随昼夜/天气渐变）
//  - 牧栏网格（HabitatNode 列表，随世界状态增删）
//  - 底部牌盘（TileTray）：玩家从这里拖牌到某个牧栏的喂养通道
//  - 拖拽投喂交互、产出/喜好特效
//
//  场景持有对 RanchWorld 的引用（注入，非单例），每帧 update 调用 world.tick，
//  并订阅领域事件来播放特效。UI 面板（商店/图鉴/任务）由上层 RanchStage 以 UIKit 叠加。
//

import SpriteKit

final class RanchScene: SKScene {

    private let world: RanchWorld

    // 图层
    private let skyTop = SKSpriteNode()
    private let skyNode = SKShapeNode()
    private let boardLayer = SKNode()
    private let trayLayer = SKNode()

    // 牌盘可视
    private var trayTileNodes: [TileChip] = []
    private let trayBG = SKShapeNode()

    // 牧栏可视
    private var habitatNodes: [HabitatNode] = []

    // 拖拽状态
    private var draggingIndex: Int? = nil
    private var dragGhost: TileChip? = nil

    // 事件订阅
    private var tokens: [EventToken] = []

    // 计时
    private var lastUpdate: TimeInterval = 0

    // 布局常量
    private let trayHeight: CGFloat = 110

    // 上下两端预留给 UIKit chrome（资源条 / 功能 dock）的空间。
    // 由 RanchStage 依据真实安全区 + 条高注入，避免硬编码刘海/home indicator。
    var topReserve: CGFloat = 92 { didSet { relayoutChrome() } }
    var bottomReserve: CGFloat = 0 { didSet { relayoutChrome() } }

    private func relayoutChrome() {
        guard view != nil else { return }   // 尚未 didMove 时由 didMove 统一构建
        rebuildHabitats()
        buildTray()
    }

    init(world: RanchWorld, size: CGSize) {
        self.world = world
        super.init(size: size)
        scaleMode = .resizeFill
        anchorPoint = CGPoint(x: 0, y: 0)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        buildSky()
        addChild(boardLayer)
        addChild(trayLayer)
        rebuildHabitats()
        buildTray()
        wireEvents()
        applyWeatherSky(world.climate.current, night: world.clock.isNight)
    }

    // MARK: - 天空背景

    private func buildSky() {
        skyNode.strokeColor = .clear
        skyNode.zPosition = -10
        addChild(skyNode)
        skyTop.zPosition = -9
        addChild(skyTop)
        layoutSky()
    }

    private func layoutSky() {
        skyNode.path = CGPath(rect: CGRect(origin: .zero, size: size), transform: nil)
    }

    /// 用一张竖直渐变贴图作为天空。
    private func applyWeatherSky(_ weather: WeatherKind, night: Bool) {
        let grad = weather.skyGradient
        let top = night ? dim(grad.top) : grad.top
        let bottom = night ? dim(grad.bottom) : grad.bottom
        let tex = SKTexture(gradientTop: top, bottom: bottom, size: CGSize(width: 8, height: 256))
        skyTop.texture = tex
        skyTop.size = size
        skyTop.position = CGPoint(x: size.width/2, y: size.height/2)
        skyNode.fillColor = .clear
    }

    private func dim(_ c: (CGFloat, CGFloat, CGFloat)) -> (CGFloat, CGFloat, CGFloat) {
        (c.0 * 0.4 + 0.05, c.1 * 0.4 + 0.06, c.2 * 0.45 + 0.12)
    }

    // MARK: - 牧栏网格

    private func rebuildHabitats() {
        habitatNodes.forEach { $0.removeFromParent() }
        habitatNodes.removeAll()

        let habitats = world.pasture.habitats
        guard !habitats.isEmpty else { return }

        let columns = 2
        let spacing: CGFloat = 14

        // 纵向可用区：顶部资源条之下、底部牌盘之上的这一段。
        let areaTop = size.height - topReserve
        let areaBottom = bottomReserve + trayHeight + 20
        let availableH = max(120, areaTop - areaBottom)

        let rows = Int(ceil(Double(habitats.count) / Double(columns)))

        // 先按宽度给出理想卡片尺寸……
        let usableW = size.width - spacing * CGFloat(columns + 1)
        var cardW = usableW / CGFloat(columns)
        var cardH = cardW * 1.18

        // ……再用可用高度夹住，避免宽屏（如 iPad 兼容模式）下卡片纵向溢出压到牌盘。
        let maxCardH = (availableH - spacing * CGFloat(max(0, rows - 1))) / CGFloat(max(1, rows))
        if cardH > maxCardH {
            cardH = maxCardH
            cardW = min(cardW, cardH / 1.18)   // 维持原始宽高比
        }

        // 网格整体水平居中（夹高后 cardW 可能变窄，居中比贴左更稳）。
        let blockW = CGFloat(columns) * cardW + CGFloat(columns - 1) * spacing
        let startX = max(spacing, (size.width - blockW) / 2)

        for (i, entity) in habitats.enumerated() {
            let node = HabitatNode(entity: entity, size: CGSize(width: cardW, height: cardH))
            let col = i % columns
            let row = i / columns
            let x = startX + cardW/2 + CGFloat(col) * (cardW + spacing)
            let y = (areaTop - cardH/2 - 10) - CGFloat(row) * (cardH + spacing)
            node.position = CGPoint(x: x, y: y)
            node.zPosition = 1
            boardLayer.addChild(node)
            habitatNodes.append(node)
            // 出场动画。
            node.setScale(0.3)
            node.alpha = 0
            node.run(.group([.scale(to: 1, duration: 0.3), .fadeIn(withDuration: 0.3)]))
        }
        clampBoardScroll()
    }

    // MARK: - 牌盘

    private func buildTray() {
        trayLayer.removeAllChildren()
        trayTileNodes.removeAll()
        // 牌盘整体抬升到底部 dock 之上（含安全区）。
        trayLayer.position = CGPoint(x: 0, y: bottomReserve)

        let rect = CGRect(x: 8, y: 8, width: size.width - 16, height: trayHeight - 16)
        trayBG.path = CGPath(roundedRect: rect, cornerWidth: 18, cornerHeight: 18, transform: nil)
        trayBG.fillColor = UIColor(white: 1, alpha: 0.82)
        trayBG.strokeColor = UIColor(white: 0.6, alpha: 0.5)
        trayBG.lineWidth = 1
        trayBG.zPosition = 5
        trayLayer.addChild(trayBG)

        let hint = SKLabelNode(text: "Drag a tile onto an animal ↑")
        hint.fontName = "AvenirNext-DemiBold"
        hint.fontSize = 12
        hint.fontColor = UIColor(red: 0.20, green: 0.24, blue: 0.32, alpha: 1)
        hint.verticalAlignmentMode = .center
        hint.zPosition = 7

        // 文字底部垫一层浅色胶囊，进一步与牌盘白底拉开层次。
        let pad = CGSize(width: hint.frame.width + 22, height: 20)
        let hintBG = SKShapeNode(rectOf: pad, cornerRadius: 10)
        hintBG.fillColor = UIColor(red: 0.93, green: 0.95, blue: 0.99, alpha: 0.95)
        hintBG.strokeColor = UIColor(red: 0.78, green: 0.82, blue: 0.90, alpha: 1)
        hintBG.lineWidth = 1
        hintBG.position = CGPoint(x: size.width/2, y: trayHeight - 10)
        hintBG.zPosition = 6
        hint.position = .zero
        hintBG.addChild(hint)
        trayLayer.addChild(hintBG)

        layoutTrayTiles()
    }

    private func layoutTrayTiles() {
        // 同步可视牌数量。
        let tray = world.river.tray
        let slotW = (size.width - 32) / CGFloat(TileRiver.capacity)
        let chipSize = CGSize(width: min(slotW - 8, 58), height: trayHeight - 40)
        while trayTileNodes.count < tray.count {
            let chip = TileChip(size: chipSize)
            chip.zPosition = 7
            trayLayer.addChild(chip)
            trayTileNodes.append(chip)
        }
        while trayTileNodes.count > tray.count {
            trayTileNodes.removeLast().removeFromParent()
        }

        for (i, tile) in tray.enumerated() {
            let node = trayTileNodes[i]
            node.apply(tile)
            // 拖拽中的牌跟随手指，不在此重排。
            if draggingIndex == i { continue }
            node.position = CGPoint(x: 16 + slotW * (CGFloat(i) + 0.5), y: trayHeight/2)
        }
    }

    // MARK: - 事件特效

    private func wireEvents() {
        tokens.append(world.bus.observe(HarvestYieldedEvent.self) { [weak self] ev in
            guard let self = self, let node = self.node(for: ev.habitatID) else { return }
            node.celebrateYield(ev.resource, amount: ev.amount)
        })
        tokens.append(world.bus.observe(TileConsumedEvent.self) { [weak self] ev in
            guard ev.wasPreferred, let self = self, let node = self.node(for: ev.habitatID) else { return }
            node.celebratePreferred()
        })
        tokens.append(world.bus.observe(WeatherShiftedEvent.self) { [weak self] ev in
            guard let self = self else { return }
            self.applyWeatherSky(ev.weather, night: self.world.clock.isNight)
        })
        tokens.append(world.bus.observe(DayPhaseShiftedEvent.self) { [weak self] ev in
            guard let self = self else { return }
            self.applyWeatherSky(self.world.climate.current, night: ev.isNight)
        })
        tokens.append(world.bus.observe(HabitatRaisedEvent.self) { [weak self] _ in
            self?.rebuildHabitats()
        })
        tokens.append(world.bus.observe(TileRoutedEvent.self) { [weak self] ev in
            self?.flyRoutedTile(ev.tile, to: ev.habitatID, preferred: ev.preferredBound)
        })
    }

    private func node(for id: UUID) -> HabitatNode? {
        habitatNodes.first { $0.entity.id == id }
    }

    // MARK: - 主循环

    override func update(_ currentTime: TimeInterval) {
        if lastUpdate == 0 { lastUpdate = currentTime }
        var dt = currentTime - lastUpdate
        lastUpdate = currentTime
        // 夹住异常长帧（切后台回来）。
        dt = min(dt, 1.0/20.0)

        world.tick(realDelta: dt)

        // 刷新可视。
        for node in habitatNodes { node.refresh() }
        layoutTrayTiles()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard skyTop.parent != nil else { return }
        layoutSky()
        applyWeatherSky(world.climate.current, night: world.clock.isNight)
        rebuildHabitats()
        buildTray()
    }

    // MARK: - 拖拽投喂

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let p = touch.location(in: self)
        // 命中底部牌盘里的某张牌？
        if p.y < bottomReserve + trayHeight + 30 {
            if let idx = trayTileIndex(at: p) {
                beginDrag(index: idx, at: p)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let ghost = dragGhost else { return }
        ghost.position = touch.location(in: self)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let idx = draggingIndex else { return }
        let p = touch.location(in: self)
        defer { endDrag() }

        // 落点命中哪个牧栏？
        if let node = habitatNodeAt(p) {
            let tile = world.river.tray.indices.contains(idx) ? world.river.tray[idx] : nil
            if world.dropTrayTile(at: idx, into: node.entity.id) {
                // 投放成功的小反馈。
                if let tile = tile { flashDropFeedback(tile, at: node.position) }
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endDrag()
    }

    private func trayTileIndex(at p: CGPoint) -> Int? {
        let slotW = (size.width - 32) / CGFloat(TileRiver.capacity)
        let localY = p.y - bottomReserve   // 牌盘层已上移，换算到层内坐标
        for i in world.river.tray.indices {
            let cx = 16 + slotW * (CGFloat(i) + 0.5)
            if abs(p.x - cx) < slotW/2 && localY < trayHeight { return i }
        }
        return nil
    }

    private func beginDrag(index: Int, at p: CGPoint) {
        guard world.river.tray.indices.contains(index) else { return }
        draggingIndex = index
        let ghost = TileChip(size: CGSize(width: 64, height: 80))
        ghost.apply(world.river.tray[index])
        ghost.zPosition = 100
        ghost.position = p
        ghost.alpha = 0.95
        ghost.setScale(1.05)
        addChild(ghost)
        dragGhost = ghost
        // 隐藏原位牌。
        if trayTileNodes.indices.contains(index) { trayTileNodes[index].alpha = 0.25 }
    }

    private func endDrag() {
        dragGhost?.removeFromParent()
        dragGhost = nil
        if let idx = draggingIndex, trayTileNodes.indices.contains(idx) {
            trayTileNodes[idx].alpha = 1
        }
        draggingIndex = nil
        layoutTrayTiles()
    }

    private func habitatNodeAt(_ p: CGPoint) -> HabitatNode? {
        for node in habitatNodes {
            let half = CGSize(width: node.cardSize.width/2, height: node.cardSize.height/2)
            let rect = CGRect(x: node.position.x - half.width, y: node.position.y - half.height,
                              width: node.cardSize.width, height: node.cardSize.height)
            if rect.contains(p) { return node }
        }
        return nil
    }

    private func flashDropFeedback(_ tile: MahjongTile, at point: CGPoint) {
        let spark = TileChip(size: CGSize(width: 56, height: 70))
        spark.apply(tile)
        spark.position = point
        spark.zPosition = 50
        addChild(spark)
        spark.run(.sequence([
            .group([.scale(to: 0.4, duration: 0.3), .fadeOut(withDuration: 0.3)]),
            .removeFromParent()
        ]))
    }

    /// 传送带自动投送：一张牌从牌盘上方飞向目标动物，到达后轻微迸发。
    /// 让“自动流”可见，呼应需求第六节的传送带玩法观感。
    private func flyRoutedTile(_ tile: MahjongTile, to habitatID: UUID, preferred: Bool) {
        guard let target = node(for: habitatID) else { return }
        let chip = TileChip(size: CGSize(width: 44, height: 56))
        chip.apply(tile)
        // 起点：牌盘上方居中处。
        let start = CGPoint(x: size.width/2, y: bottomReserve + trayHeight + 16)
        chip.position = start
        chip.zPosition = 80
        chip.alpha = 0.0
        chip.setScale(0.85)
        addChild(chip)

        // 目标：动物卡片喂养通道入口附近。
        let dest = CGPoint(x: target.position.x,
                           y: target.position.y + target.cardSize.height * 0.32)
        let arc = SKAction.group([
            .move(to: dest, duration: 0.5),
            .sequence([.fadeAlpha(to: 0.95, duration: 0.12),
                       .wait(forDuration: 0.26),
                       .fadeOut(withDuration: 0.12)]),
            .scale(to: preferred ? 1.05 : 0.9, duration: 0.5)
        ])
        arc.timingMode = .easeInEaseOut
        chip.run(.sequence([arc, .removeFromParent()]))

        // 命中喜好/组合：目标动物冒一颗小星点缀。
        if preferred {
            target.run(.wait(forDuration: 0.5)) {
                target.celebratePreferred()
            }
        }
    }

    // 预留：网格滚动（动物多时）。当前网格在可视范围内，保留接口。
    private func clampBoardScroll() {
        boardLayer.position = .zero
    }
}

// MARK: - 渐变贴图工具

extension SKTexture {
    /// 生成竖直双色渐变贴图。
    convenience init(gradientTop top: (CGFloat, CGFloat, CGFloat),
                     bottom: (CGFloat, CGFloat, CGFloat),
                     size: CGSize) {
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            let colors = [
                UIColor(red: top.0, green: top.1, blue: top.2, alpha: 1).cgColor,
                UIColor(red: bottom.0, green: bottom.1, blue: bottom.2, alpha: 1).cgColor
            ]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors as CFArray, locations: [0, 1])!
            // 顶部颜色在图像顶部（y=0），SpriteKit 纹理默认上下翻转，故从下往上画。
            ctx.cgContext.drawLinearGradient(gradient,
                                             start: CGPoint(x: 0, y: size.height),
                                             end: CGPoint(x: 0, y: 0),
                                             options: [])
        }
        self.init(image: image)
    }

    /// 生成一张实心白色圆形贴图（用于粒子）。
    static func solidCircle(radius: CGFloat) -> SKTexture {
        let side = radius * 2
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { ctx in
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return SKTexture(image: image)
    }
}

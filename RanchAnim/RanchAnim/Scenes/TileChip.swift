//
//  TileChip.swift
//  Scenes
//
//  一张「可视的麻将牌」。把 Unicode 麻将字形包进一张高对比的牌面卡片里：
//  象牙底 + 花色描边 + 深色字形 + 左上角点数。
//  解决「白色字形画在浅色背景上看不清」的根本问题 —— 牌面自带卡底，
//  无论字形被系统渲染成线稿还是彩色都清晰可辨。
//
//  纯视图组件，无状态、无玩法逻辑；牌盘 / 动物通道 / 拖拽幽灵 / 投喂火花共用。
//

import SpriteKit

final class TileChip: SKNode {

    private let body = SKShapeNode()
    private let glyphLabel = SKLabelNode()
    private let rankLabel = SKLabelNode()

    /// 牌面尺寸（外接矩形）。
    let chipSize: CGSize

    init(size: CGSize) {
        self.chipSize = size
        super.init()
        buildBody()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildBody() {
        let rect = CGRect(x: -chipSize.width/2, y: -chipSize.height/2,
                          width: chipSize.width, height: chipSize.height)
        let radius = min(chipSize.width, chipSize.height) * 0.18
        body.path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        body.fillColor = UIColor(red: 0.98, green: 0.97, blue: 0.90, alpha: 1)  // 象牙白
        body.lineWidth = 2
        body.zPosition = 0
        addChild(body)

        glyphLabel.verticalAlignmentMode = .center
        glyphLabel.horizontalAlignmentMode = .center
        glyphLabel.fontSize = chipSize.height * 0.52
        glyphLabel.position = CGPoint(x: 0, y: -chipSize.height * 0.04)
        glyphLabel.zPosition = 1
        addChild(glyphLabel)

        rankLabel.fontName = "AvenirNext-Bold"
        rankLabel.verticalAlignmentMode = .top
        rankLabel.horizontalAlignmentMode = .left
        rankLabel.fontSize = chipSize.height * 0.22
        rankLabel.position = CGPoint(x: -chipSize.width/2 + 5, y: chipSize.height/2 - 4)
        rankLabel.zPosition = 1
        addChild(rankLabel)
    }

    /// 用某张牌装载牌面外观（花色配色 + 字形 + 点数）。
    func apply(_ tile: MahjongTile) {
        let (r, g, b) = tile.suit.tint
        let accent = UIColor(red: r, green: g, blue: b, alpha: 1)
        let ink = UIColor(red: r * 0.45, green: g * 0.45, blue: b * 0.45, alpha: 1)  // 深色字
        body.strokeColor = accent
        glyphLabel.text = tile.glyph
        glyphLabel.fontColor = ink
        rankLabel.text = "\(tile.rank)"
        rankLabel.fontColor = accent
    }
}

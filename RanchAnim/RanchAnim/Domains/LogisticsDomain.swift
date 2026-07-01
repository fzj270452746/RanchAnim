//
//  LogisticsDomain.swift
//  Domains / LogisticsDomain
//
//  物流领域。需求第六节「创新布局玩法」是本作的核心差异化：
//  玩家不直接喂食，而是布置“运输线路”，让牌自动流向最合适的动物。
//
//  本域把需求里的三件设施建模为可安装的“导管模块”（Conduit Module）：
//  - Conveyor 传送带：开启后，牌自动从牌盘运给最匹配的动物（告别逐张手拖）。
//  - Splitter 分流器：一次可并行投送多只动物，吞吐翻倍。
//  - Merger  合流器：为连张/顺子/同花色连吃的高级动物归并“能续上组合”的牌。
//
//  TileConduit 只持有“装了哪些模块、是否启用”这类状态；
//  真正的路由决策在 FlowRouter 系统里完成（ECS 风格：状态与逻辑分离）。
//

import Foundation

/// 可安装的物流模块。命名独特，避免与通用 Manager/Service 雷同。
enum ConduitModule: String, Codable, CaseIterable {
    case conveyor   // 传送带：自动投喂
    case splitter   // 分流器：并行多目标
    case merger     // 合流器：组合归并

    var title: String {
        switch self {
        case .conveyor: return "Tile Conveyor"
        case .splitter: return "Splitter"
        case .merger:   return "Merger"
        }
    }

    var icon: String {
        switch self {
        case .conveyor: return "🛤"
        case .splitter: return "🔀"
        case .merger:   return "🧲"
        }
    }

    /// 一句话玩法说明（面板展示）。
    var blurb: String {
        switch self {
        case .conveyor: return "Tiles auto-flow to the best-matching animal."
        case .splitter: return "Feed up to 3 animals at once — triple throughput."
        case .merger:   return "Routes matching tiles to combo eaters (Panda, Dragon…)."
        }
    }

    /// 解锁/购买方式。Conveyor 在进程 Day 3 免费授予；其余花金币安装。
    var cost: ConduitUnlock {
        switch self {
        case .conveyor: return .grantedOnDay(3)
        case .splitter: return .coins(2500)
        case .merger:   return .coins(8000)
        }
    }
}

/// 模块解锁方式。
enum ConduitUnlock {
    case grantedOnDay(Int)   // 进程到期免费授予
    case coins(Int)          // 金币购买
}

/// 牌流导管：持有已安装模块与启用状态。它是“线路布局”的真相源，由 RanchWorld 持有。
/// 路由的实际计算交给 FlowRouter（无状态系统），本类只保存配置与一个瞬态投送节拍。
final class TileConduit {

    private let bus: EventBus

    /// 已安装的模块集合。
    private(set) var installed: Set<ConduitModule>
    /// 玩家是否启用自动投喂（即使装了传送带也可手动关闭，回到纯手拖）。
    private(set) var isActive: Bool

    /// 距下一次投送的剩余秒（瞬态，不入存档）。让自动流“看得见地”一张张走。
    var dispatchCooldown: TimeInterval = 0

    init(installed: Set<ConduitModule>, isActive: Bool, bus: EventBus) {
        self.installed = installed
        self.isActive = isActive
        self.bus = bus
    }

    /// 是否装了传送带（自动投喂的前提）。
    var hasConveyor: Bool { installed.contains(.conveyor) }
    /// 是否真正在自动运转。
    var isRunning: Bool { isActive && hasConveyor }

    func has(_ module: ConduitModule) -> Bool { installed.contains(module) }

    /// 安装一个模块（购买/授予成功后调用）。
    func install(_ module: ConduitModule) {
        guard !installed.contains(module) else { return }
        installed.insert(module)
        // 首次装上传送带时默认开启。
        if module == .conveyor { isActive = true }
        bus.emit(ConduitModuleInstalledEvent(module: module))
    }

    /// 切换自动投喂开关。
    func setActive(_ on: Bool) {
        guard hasConveyor else { isActive = false; return }
        isActive = on
        bus.emit(ConduitToggledEvent(isActive: on))
    }

    /// 本次投送窗口可并行投喂的动物数（分流器决定吞吐）。
    var dispatchBudget: Int { installed.contains(.splitter) ? 3 : 1 }
    /// 是否启用组合归并（合流器）。
    var mergerEnabled: Bool { installed.contains(.merger) }
}

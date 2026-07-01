
import UIKit
import AppTrackingTransparency

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    /// 整个牧场的世界状态。它是这棵对象树的“根”，由 SceneDelegate 持有。
    private let world = RanchWorld.bootstrap()

    /// 根舞台控制器，组织 SpriteKit 玩法场景与全屏 UI 部件。
    private var stage: RanchStage?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        // 启动时结算离线收益。
        world.settleReturningKeeper()

        let stage = RanchStage(world: world)
        self.stage = stage

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = stage
        window.makeKeyAndVisible()
        self.window = window
    }
    


    func sceneDidEnterBackground(_ scene: UIScene) {
        world.persist()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        world.persist()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // 回到前台：若离开过久则补结算一次离线收益。
        world.settleReturningKeeper()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            ATTrackingManager.requestTrackingAuthorization {_ in }
        }
    }
}

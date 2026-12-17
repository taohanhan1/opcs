import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // 清掉上次安装/旧版本残留的 Scene 会话，强制系统重新读取新版 Scene 配置
        application.openSessions.forEach { session in
            application.requestSceneSessionDestruction(session, options: nil, errorHandler: nil)
        }

        // 兜底窗口：就算 SceneDelegate 没被触发也能出界面
        if window == nil {
            let fallback = UIWindow(frame: UIScreen.main.bounds)
            fallback.rootViewController = WebViewController()
            fallback.makeKeyAndVisible()
            window = fallback
        }
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        // 不靠 Info.plist 里的类名字符串，直接把 SceneDelegate 交给系统
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = WebViewController()
        window.makeKeyAndVisible()
        self.window = window
    }
}
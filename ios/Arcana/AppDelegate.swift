import HotwireNative
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        configureHotwire()
        return true
    }

    private func configureHotwire() {
        // Regras de navegação: arquivo local primeiro, depois a versão do servidor (se existir).
        if let localFile = Bundle.main.url(forResource: "path-configuration", withExtension: "json") {
            Hotwire.loadPathConfiguration(from: [
                .file(localFile),
                .server(AppConfig.remotePathConfigurationURL)
            ])
        }

        // O Rails pode reconhecer o app pelo user agent ("Hotwire Native iOS; ArcanaiOS").
        Hotwire.config.applicationUserAgentPrefix = "ArcanaiOS;"

        #if DEBUG
        Hotwire.config.debugLoggingEnabled = true
        #endif
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}

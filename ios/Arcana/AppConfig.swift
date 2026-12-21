import Foundation

/// Configuração lida do Info.plist (o valor vem de Config/Debug.xcconfig ou Release.xcconfig).
enum AppConfig {
    static let baseURL: URL = {
        guard
            let value = Bundle.main.object(forInfoDictionaryKey: "ArcanaBaseURL") as? String,
            let url = URL(string: value)
        else {
            fatalError("ArcanaBaseURL ausente ou inválida no Info.plist")
        }
        return url
    }()

    /// Primeira tela do app: a home do Rails (root "home#index").
    static var startURL: URL { baseURL }

    /// Path configuration servida pelo Rails (opcional, ainda não existe no servidor).
    static var remotePathConfigurationURL: URL {
        baseURL.appending(path: "configurations/ios_v1.json")
    }
}

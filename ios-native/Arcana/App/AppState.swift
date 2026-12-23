import SwiftUI

/// Estado global: sessão, servidor em uso e partida aberta.
@Observable
final class AppState {
    enum Phase { case launching, signedOut, signedIn }

    private(set) var api: ArcanaAPI
    private(set) var phase: Phase = .launching
    private(set) var user: User?
    private(set) var rules: Rules = MockServer.rulesValue
    private(set) var usingMock: Bool

    /// Partida aberta em tela cheia.
    var activeGameId: Int?
    /// Deck e dificuldade da última partida contra a CPU, para o botão もう一度対戦.
    var lastCPUSetup: CPUSetup?
    struct CPUSetup: Equatable { let deckId: Int; let difficulty: String }
    var selectedTab: MainTab = .home
    /// Aumenta quando cartas/decks mudam, para as listas recarregarem.
    var dataVersion = 0

    private var tokenAccount: String { usingMock ? "mock" : "live" }

    init() {
        let mock = AppConfig.useMock
        usingMock = mock
        api = mock ? MockServer() : HTTPClient()
    }

    func bootstrap() async {
        try? await Task.sleep(for: SplashView.duration) // tempo da animação da splash
        if let fetched = try? await api.rules() { rules = fetched }
        guard let saved = TokenStore.load(account: tokenAccount) else {
            phase = .signedOut
            return
        }
        api.token = saved
        do {
            user = try await api.me()
            phase = .signedIn
        } catch {
            TokenStore.delete(account: tokenAccount)
            api.token = nil
            phase = .signedOut
        }
    }

    func signIn(email: String, password: String) async throws {
        accept(try await api.signIn(email: email, password: password))
    }

    func signUp(email: String, password: String, confirmation: String, username: String) async throws {
        accept(try await api.signUp(email: email, password: password, passwordConfirmation: confirmation, username: username))
    }

    private func accept(_ auth: AuthResponse) {
        api.token = auth.token
        TokenStore.save(auth.token, account: tokenAccount)
        user = auth.user
        selectedTab = .home
        phase = .signedIn
    }

    func signOut() async {
        try? await api.signOut()
        clearSession()
    }

    func deleteAccount(password: String) async throws {
        try await api.deleteAccount(password: password)
        clearSession()
    }

    /// Chamado também quando a API responde 401.
    func clearSession() {
        TokenStore.delete(account: tokenAccount)
        api.token = nil
        user = nil
        activeGameId = nil
        lastCPUSetup = nil
        phase = .signedOut
    }

    func handle(_ error: Error) -> String {
        if let api = error as? APIError {
            if api.status == 401 && api.code == "unauthorized" { clearSession() }
            return api.message
        }
        return error.localizedDescription
    }

    /// Troca entre o servidor simulado e a API real (só para desenvolvimento).
    func setUseMock(_ value: Bool) {
        guard value != usingMock else { return }
        AppConfig.useMock = value
        usingMock = value
        api = value ? MockServer() : HTTPClient()
        user = nil
        phase = .launching
        Task { await bootstrap() }
    }

    func dataChanged() { dataVersion += 1 }
}

enum MainTab: Hashable, CaseIterable {
    case home, battle, cards, decks, settings

    var label: String {
        switch self {
        case .home: "ホーム"
        case .battle: "対戦"
        case .cards: "カード"
        case .decks: "デッキ"
        case .settings: "設定"
        }
    }

    var icon: ArcanaIcon {
        switch self {
        case .home: .home
        case .battle: .battle
        case .cards: .cards
        case .decks: .deck
        case .settings: .config
        }
    }
}

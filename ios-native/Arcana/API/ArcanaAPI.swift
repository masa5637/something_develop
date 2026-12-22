import Foundation

/// Tudo o que o app pede ao servidor. Duas implementações:
/// - `HTTPClient`: a API real do Rails (/api/v1), quando o masa publicar.
/// - `MockServer`: servidor simulado em memória, com as mesmas regras do app/models/game.rb.
protocol ArcanaAPI: AnyObject {
    var token: String? { get set }

    // Conta
    func signIn(email: String, password: String) async throws -> AuthResponse
    func signUp(email: String, password: String, passwordConfirmation: String, username: String) async throws -> AuthResponse
    func signOut() async throws
    func me() async throws -> User
    func deleteAccount(password: String) async throws

    // Regras
    func rules() async throws -> Rules

    // Cartas
    func cards() async throws -> [Card]
    func card(id: Int) async throws -> Card
    func createCard(_ input: CardInput, image: Data?) async throws -> Card
    func updateCard(id: Int, _ input: CardInput, image: Data?) async throws -> Card
    func deleteCard(id: Int) async throws
    func duplicateCard(id: Int) async throws -> Card

    // Decks
    func decks() async throws -> [Deck]
    func deck(id: Int) async throws -> Deck
    func createDeck(name: String) async throws -> Deck
    func renameDeck(id: Int, name: String) async throws -> Deck
    func deleteDeck(id: Int) async throws
    func addCard(deckId: Int, cardId: Int) async throws -> Deck
    func removeCard(deckId: Int, cardId: Int) async throws -> Deck

    // Lobby
    func startCPUGame(deckId: Int, difficulty: String) async throws -> GameState
    func createRoom(deckId: Int) async throws -> GameState
    func joinRoom(code: String, deckId: Int) async throws -> GameState
    /// Partida aleatória: devolve a partida já começada (achou alguém) ou uma sala em espera (matchmaking).
    func randomMatch(deckId: Int) async throws -> GameState
    func closeRoom(id: Int) async throws
    func currentGame() async throws -> GameState?
    func recentGames() async throws -> [GameSummary]

    // Partida
    func game(id: Int) async throws -> GameState
    func poll(id: Int) async throws -> PollResponse
    func perform(_ action: GameAction, gameId: Int) async throws -> GameState
}

enum AppConfig {
    static var baseURL: URL {
        let value = Bundle.main.object(forInfoDictionaryKey: "ArcanaBaseURL") as? String ?? "http://localhost:3000"
        return URL(string: value) ?? URL(string: "http://localhost:3000")!
    }

    /// Valor padrão vindo do xcconfig; o jogador (dev) pode trocar em 設定 > 開発者.
    static var defaultUseMock: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "ArcanaUseMock") as? String) == "YES"
    }

    static var useMock: Bool {
        get { UserDefaults.standard.object(forKey: "useMock") as? Bool ?? defaultUseMock }
        set { UserDefaults.standard.set(newValue, forKey: "useMock") }
    }
}

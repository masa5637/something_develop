import Foundation
import Security

/// Cliente da API real (/api/v1) com token Bearer.
final class HTTPClient: ArcanaAPI {
    let baseURL: URL
    var token: String?
    private let session: URLSession

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }()

    init(baseURL: URL = AppConfig.baseURL, token: String? = nil) {
        self.baseURL = baseURL.appending(path: "api/v1")
        self.token = token
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: config)
    }

    // MARK: Núcleo

    private struct Empty: Codable {}

    private func request<T: Decodable>(
        _ method: String, _ path: String,
        json: (any Encodable)? = nil,
        multipart: (body: Data, boundary: String)? = nil,
        as type: T.Type = T.self
    ) async throws -> T {
        var req = URLRequest(url: baseURL.appending(path: path))
        req.httpMethod = method
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let json {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try encoder.encode(json)
        } else if let multipart {
            req.setValue("multipart/form-data; boundary=\(multipart.boundary)", forHTTPHeaderField: "Content-Type")
            req.httpBody = multipart.body
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        guard (200..<300).contains(status) else {
            if let body = try? decoder.decode(APIErrorBody.self, from: data) {
                let detail = body.error.details?.messages?.joined(separator: "\n")
                throw APIError(status: status, code: body.error.code, message: detail ?? body.error.message)
            }
            if status == 401 { throw APIError.unauthorized }
            throw APIError(status: status, code: "http_\(status)", message: "エラーが発生しました（\(status)）")
        }

        if T.self == Empty.self || data.isEmpty {
            if let empty = Empty() as? T { return empty }
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            #if DEBUG
            print("Decoding \(T.self) failed:", error, String(data: data, encoding: .utf8) ?? "")
            #endif
            throw APIError.decoding
        }
    }

    private func send(_ method: String, _ path: String, json: (any Encodable)? = nil) async throws {
        let _: Empty = try await request(method, path, json: json)
    }

    // MARK: Conta

    private struct UserBox: Codable { let user: User }

    func signIn(email: String, password: String) async throws -> AuthResponse {
        try await request("POST", "auth/sign_in", json: ["email": email, "password": password, "device_name": deviceName])
    }

    func signUp(email: String, password: String, passwordConfirmation: String, username: String) async throws -> AuthResponse {
        try await request("POST", "auth/sign_up", json: [
            "email": email, "password": password, "password_confirmation": passwordConfirmation,
            "username": username, "device_name": deviceName,
        ])
    }

    func signOut() async throws { try await send("DELETE", "auth/sign_out") }

    func me() async throws -> User {
        let box: UserBox = try await request("GET", "me")
        return box.user
    }

    func deleteAccount(password: String) async throws {
        try await send("DELETE", "me", json: ["password": password])
    }

    private var deviceName: String { "iPhone" }

    // MARK: Regras

    func rules() async throws -> Rules { try await request("GET", "rules") }

    // MARK: Cartas

    private struct CardBox: Codable { let card: Card }
    private struct CardsBox: Codable { let cards: [Card] }
    private struct CardPayload: Encodable { let card: CardInput }

    func cards() async throws -> [Card] {
        let box: CardsBox = try await request("GET", "cards")
        return box.cards
    }

    func card(id: Int) async throws -> Card {
        let box: CardBox = try await request("GET", "cards/\(id)")
        return box.card
    }

    func createCard(_ input: CardInput, image: Data?) async throws -> Card {
        try await saveCard(method: "POST", path: "cards", input: input, image: image)
    }

    func updateCard(id: Int, _ input: CardInput, image: Data?) async throws -> Card {
        try await saveCard(method: "PATCH", path: "cards/\(id)", input: input, image: image)
    }

    private func saveCard(method: String, path: String, input: CardInput, image: Data?) async throws -> Card {
        let clean = input.cleaned
        let box: CardBox
        if let image {
            box = try await request(method, path, multipart: Multipart.card(clean, image: image))
        } else {
            box = try await request(method, path, json: CardPayload(card: clean))
        }
        return box.card
    }

    func deleteCard(id: Int) async throws { try await send("DELETE", "cards/\(id)") }

    func duplicateCard(id: Int) async throws -> Card {
        let box: CardBox = try await request("POST", "cards/\(id)/duplicate")
        return box.card
    }

    // MARK: Decks

    private struct DeckBox: Codable { let deck: Deck }
    private struct DecksBox: Codable { let decks: [Deck] }

    func decks() async throws -> [Deck] {
        let box: DecksBox = try await request("GET", "decks")
        return box.decks
    }

    func deck(id: Int) async throws -> Deck {
        let box: DeckBox = try await request("GET", "decks/\(id)")
        return box.deck
    }

    func createDeck(name: String) async throws -> Deck {
        let box: DeckBox = try await request("POST", "decks", json: ["deck": ["name": name]])
        return box.deck
    }

    func renameDeck(id: Int, name: String) async throws -> Deck {
        let box: DeckBox = try await request("PATCH", "decks/\(id)", json: ["deck": ["name": name]])
        return box.deck
    }

    func deleteDeck(id: Int) async throws { try await send("DELETE", "decks/\(id)") }

    func addCard(deckId: Int, cardId: Int) async throws -> Deck {
        let box: DeckBox = try await request("POST", "decks/\(deckId)/cards/\(cardId)")
        return box.deck
    }

    func removeCard(deckId: Int, cardId: Int) async throws -> Deck {
        let box: DeckBox = try await request("DELETE", "decks/\(deckId)/cards/\(cardId)")
        return box.deck
    }

    // MARK: Lobby

    private struct GameBox: Codable { let game: GameState? }
    private struct GamesBox: Codable { let games: [GameSummary] }

    private func game(_ method: String, _ path: String, json: (any Encodable)? = nil) async throws -> GameState {
        let box: GameBox = try await request(method, path, json: json)
        guard let game = box.game else { throw APIError.decoding }
        return game
    }

    func startCPUGame(deckId: Int, difficulty: String) async throws -> GameState {
        try await game("POST", "games", json: ["deck_id": AnyEncodable(deckId), "difficulty": AnyEncodable(difficulty)])
    }

    func createRoom(deckId: Int) async throws -> GameState {
        try await game("POST", "games/rooms", json: ["deck_id": deckId])
    }

    func joinRoom(code: String, deckId: Int) async throws -> GameState {
        try await game("POST", "games/rooms/join", json: ["room_code": AnyEncodable(code), "deck_id": AnyEncodable(deckId)])
    }

    func randomMatch(deckId: Int) async throws -> GameState {
        try await game("POST", "games/rooms/random", json: ["deck_id": deckId])
    }

    func closeRoom(id: Int) async throws { try await send("DELETE", "games/\(id)") }

    func currentGame() async throws -> GameState? {
        let box: GameBox = try await request("GET", "games/current")
        return box.game
    }

    func recentGames() async throws -> [GameSummary] {
        let box: GamesBox = try await request("GET", "games")
        return box.games
    }

    // MARK: Partida

    func game(id: Int) async throws -> GameState { try await game("GET", "games/\(id)") }

    func poll(id: Int) async throws -> PollResponse { try await request("GET", "games/\(id)/poll") }

    func perform(_ action: GameAction, gameId: Int) async throws -> GameState {
        try await game("POST", "games/\(gameId)/\(action.path)", json: action.body)
    }
}

/// Embrulho para misturar tipos num dicionário JSON.
struct AnyEncodable: Encodable {
    private let encodeFn: (Encoder) throws -> Void
    init<T: Encodable>(_ value: T) { encodeFn = value.encode }
    func encode(to encoder: Encoder) throws { try encodeFn(encoder) }
}

/// Corpo multipart com os mesmos nomes do formulário web (card[name], card[image]…).
enum Multipart {
    static func card(_ input: CardInput, image: Data) -> (body: Data, boundary: String) {
        let boundary = "ArcanaBoundary-\(UUID().uuidString)"
        var body = Data()
        func field(_ name: String, _ value: String?) {
            guard let value else { return }
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"card[\(name)]\"\r\n\r\n\(value)\r\n".data(using: .utf8)!)
        }
        field("name", input.name)
        field("card_type", input.cardType.rawValue)
        field("tier", input.tier.map(String.init))
        field("attack", input.attack.map(String.init))
        field("defense", input.defense.map(String.init))
        field("effect_target", input.effectTarget)
        field("effect_action", input.effectAction)
        field("effect_value", input.effectValue.map(String.init))
        field("image_x", String(input.imageX))
        field("image_y", String(input.imageY))
        field("image_zoom", String(input.imageZoom))
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"card[image]\"; filename=\"card.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(image)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        return (body, boundary)
    }
}

/// Guarda o token no Keychain (nunca em UserDefaults).
enum TokenStore {
    private static let service = "com.arcana.native.token"

    static func load(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String, account: String) {
        delete(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: Data(token.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

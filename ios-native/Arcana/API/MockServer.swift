import Foundation

/// Servidor simulado em memória. Segue o contrato de docs/arcana/api/masa-api-v1-ja.md
/// e porta as regras de app/models/game.rb, card.rb e deck.rb, para o app funcionar
/// por inteiro antes de a API real existir. Quando a API estiver no ar, basta trocar
/// para HTTPClient (設定 > 開発者 ou ARCANA_USE_MOCK = NO).
///
/// Conta de teste: demo@arcana.app / password
/// Sala online: qualquer código de 4 letras entra numa partida contra "ルナ" (jogador simulado).
final class MockServer: ArcanaAPI {
    var token: String?

    // MARK: Banco em memória

    private struct MockUser { var user: User; var password: String }
    private struct MockDeck { var id: Int; var ownerId: Int; var name: String; var cardIds: [Int] }

    private var users: [MockUser] = []
    private var cardsById: [Int: Card] = [:]
    private var cardOwner: [Int: Int] = [:]
    private var images: [Int: URL] = [:]
    private var decksById: [Int: MockDeck] = [:]
    private var games: [Int: MockGame] = [:]
    private var history: [Int: [GameSummary]] = [:]
    private var sessions: [String: Int] = [:]
    private var nextId = 1000
    private var cpuDecks: [String: [[Int]]] = [:]

    private static let cpuUserId = -1

    init() { seed() }

    private func newId() -> Int { nextId += 1; return nextId }

    private func latency() async { try? await Task.sleep(for: .milliseconds(Int.random(in: 120...280))) }

    private func currentUserId() throws -> Int {
        guard let token else { throw APIError.unauthorized }
        if let id = sessions[token] { return id }
        // O servidor simulado recomeça a cada abertura do app: aceita o token salvo da conta de teste.
        if token.hasPrefix("mock-"), let id = Int(token.dropFirst(5)), users.contains(where: { $0.user.id == id }) {
            sessions[token] = id
            return id
        }
        throw APIError.unauthorized
    }

    private func fail(_ status: Int, _ code: String, _ message: String) -> APIError {
        APIError(status: status, code: code, message: message)
    }

    // MARK: Conta

    func signIn(email: String, password: String) async throws -> AuthResponse {
        await latency()
        let normalized = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard let entry = users.first(where: { $0.user.email == normalized }), entry.password == password else {
            throw fail(401, "invalid_credentials", "メールアドレスまたはパスワードが正しくありません")
        }
        return issueToken(for: entry.user)
    }

    func signUp(email: String, password: String, passwordConfirmation: String, username: String) async throws -> AuthResponse {
        await latency()
        let normalized = email.trimmingCharacters(in: .whitespaces).lowercased()
        var messages: [String] = []
        if !normalized.contains("@") || !normalized.contains(".") { messages.append("メールアドレスは不正な値です") }
        if users.contains(where: { $0.user.email == normalized }) { messages.append("メールアドレスはすでに存在します") }
        if password.count < 6 { messages.append("パスワードは6文字以上で入力してください") }
        if password != passwordConfirmation { messages.append("パスワード（確認用）とパスワードの入力が一致しません") }
        if !messages.isEmpty { throw fail(422, "validation_failed", messages.joined(separator: "\n")) }

        let user = User(id: newId(), email: normalized, username: username.isEmpty ? nil : username, createdAt: ISO8601DateFormatter().string(from: .now))
        users.append(MockUser(user: user, password: password))
        giveStarterCards(to: user.id)
        return issueToken(for: user)
    }

    private func issueToken(for user: User) -> AuthResponse {
        let raw = "mock-\(user.id)"
        sessions[raw] = user.id
        let expires = ISO8601DateFormatter().string(from: .now.addingTimeInterval(90 * 86_400))
        return AuthResponse(token: raw, tokenType: "Bearer", expiresAt: expires, user: user)
    }

    func signOut() async throws {
        if let token { sessions[token] = nil }
    }

    func me() async throws -> User {
        await latency()
        let id = try currentUserId()
        guard let user = users.first(where: { $0.user.id == id })?.user else { throw APIError.unauthorized }
        return user
    }

    func deleteAccount(password: String) async throws {
        await latency()
        let id = try currentUserId()
        guard let index = users.firstIndex(where: { $0.user.id == id }) else { throw APIError.unauthorized }
        guard users[index].password == password else {
            throw fail(401, "invalid_credentials", "パスワードが正しくありません")
        }
        users.remove(at: index)
        for (cardId, owner) in cardOwner where owner == id { cardsById[cardId] = nil; cardOwner[cardId] = nil }
        decksById = decksById.filter { $0.value.ownerId != id }
        games = games.filter { $0.value.hostId != id }
        sessions = sessions.filter { $0.value != id }
        history[id] = nil
    }

    // MARK: Regras (iguais às constantes dos models)

    static let rulesValue = Rules(
        card: .init(
            tiers: [300, 200, 150, 100], maxCost: 10, maxEffectValue: 300,
            monsterCosts: ["100": 1, "150": 2, "200": 3, "300": 5],
            effectTargets: [
                "enemy_monster": "相手モンスター1体", "enemy_all_monster": "相手モンスター全体",
                "self_monster": "自分のモンスター1体", "enemy_player": "相手プレイヤー（HP）", "self_player": "自分のプレイヤー（HP）",
            ],
            targetCosts: ["enemy_monster": 1, "enemy_all_monster": 2, "self_monster": 0, "enemy_player": 1, "self_player": 0],
            effectActions: [
                "destroy": "破壊（即死）させる", "damage": "ダメージを与える", "heal": "HPを回復させる",
                "atk_up": "ATKを上昇させる", "atk_down": "ATKを下降させる",
            ],
            actionCosts: ["destroy": 3, "damage": 1, "heal": 1, "atk_up": 1, "atk_down": 1],
            actionsRequireValue: ["damage", "heal", "atk_up", "atk_down"],
            singleTargetEffects: ["enemy_monster", "self_monster"]
        ),
        deck: .init(maxCards: 25, minMonster: 5, minSpell: 5, maxTier300: 2),
        game: .init(playerStartHp: 2000, cpuStartHp: 2000, handSize: 5, fieldLimit: 5, startCost: 3, costRefundRate: 0.5,
                     startMana: 1, maxMana: 10, manaPerKill: 1),
        difficulties: [.init(key: "easy", label: "弱"), .init(key: "mid", label: "中"), .init(key: "hard", label: "強")]
    )

    func rules() async throws -> Rules { Self.rulesValue }

    // MARK: Cartas

    private func ownedCard(_ id: Int) throws -> Card {
        let uid = try currentUserId()
        guard cardOwner[id] == uid, var card = cardsById[id] else { throw fail(404, "not_found", "見つかりません") }
        card.imageUrl = images[id]?.absoluteString
        card.costResource = card.isMonster ? "cost" : "mana"
        return card
    }

    func cards() async throws -> [Card] {
        await latency()
        let uid = try currentUserId()
        return cardOwner.filter { $0.value == uid }.keys.sorted(by: >).compactMap { try? ownedCard($0) }
    }

    func card(id: Int) async throws -> Card {
        await latency()
        return try ownedCard(id)
    }

    private func validate(_ input: CardInput) throws -> Card {
        let rules = Self.rulesValue
        var messages: [String] = []
        let name = input.name.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { messages.append("名前を入力してください") }
        var card = Card(id: 0, name: name, cardType: input.cardType, cost: 0)
        if input.cardType == .monster {
            let tier = input.tier ?? 0
            let atk = input.attack ?? -1, def = input.defense ?? -1
            if !rules.card.tiers.contains(tier) { messages.append("族は一覧にありません") }
            if atk < 0 || def < 0 { messages.append("攻撃力と防御力は0以上の整数で入力してください") }
            else if atk + def != tier { messages.append("攻撃力と防御力の合計は\(tier)族と一致させてください（現在: \(atk + def)）") }
            card.tier = tier; card.attack = atk; card.defense = def
            card.cost = rules.monsterCost(tier: tier)
        } else {
            let value = input.effectValue ?? 0
            if rules.needsValue(input.effectAction) && !(1...rules.card.maxEffectValue).contains(value) {
                messages.append("効果の値は1から\(rules.card.maxEffectValue)の間で入力してください")
            }
            card.effectTarget = input.effectTarget
            card.effectAction = input.effectAction
            card.effectValue = rules.needsValue(input.effectAction) ? value : nil
            card.effectDescription = rules.describe(target: input.effectTarget, action: input.effectAction, value: value)
            card.cost = rules.spellCost(target: input.effectTarget, action: input.effectAction)
        }
        let f = input.focus
        if !(0...100).contains(f.x) || !(0...100).contains(f.y) { messages.append("画像の位置は0から100の間で指定してください") }
        if !(1...ImageFocus.maxZoom).contains(f.zoom) { messages.append("画像の拡大率は1から3の間で指定してください") }
        card.imageFocus = f
        if !messages.isEmpty { throw fail(422, "validation_failed", messages.joined(separator: "\n")) }
        return card
    }

    private func storeImage(_ data: Data?, for id: Int) {
        guard let data else { return }
        let url = FileManager.default.temporaryDirectory.appending(path: "mock-card-\(id)-\(UUID().uuidString).jpg")
        try? data.write(to: url)
        images[id] = url
    }

    func createCard(_ input: CardInput, image: Data?) async throws -> Card {
        await latency()
        let uid = try currentUserId()
        let template = try validate(input)
        let card = Card(id: newId(), name: template.name, cardType: template.cardType, tier: template.tier, attack: template.attack,
                        defense: template.defense, effectTarget: template.effectTarget, effectAction: template.effectAction,
                        effectValue: template.effectValue, effectDescription: template.effectDescription, cost: template.cost,
                        imageFocus: template.imageFocus)
        cardsById[card.id] = card
        cardOwner[card.id] = uid
        storeImage(image, for: card.id)
        return try ownedCard(card.id)
    }

    func updateCard(id: Int, _ input: CardInput, image: Data?) async throws -> Card {
        await latency()
        _ = try ownedCard(id)
        let template = try validate(input)
        let card = Card(id: id, name: template.name, cardType: template.cardType, tier: template.tier, attack: template.attack,
                        defense: template.defense, effectTarget: template.effectTarget, effectAction: template.effectAction,
                        effectValue: template.effectValue, effectDescription: template.effectDescription, cost: template.cost,
                        imageFocus: template.imageFocus)
        cardsById[id] = card
        storeImage(image, for: id)
        return try ownedCard(id)
    }

    func deleteCard(id: Int) async throws {
        await latency()
        _ = try ownedCard(id)
        cardsById[id] = nil
        cardOwner[id] = nil
        for key in decksById.keys { decksById[key]?.cardIds.removeAll { $0 == id } }
    }

    func duplicateCard(id: Int) async throws -> Card {
        await latency()
        let source = try ownedCard(id)
        let uid = try currentUserId()
        var copy = source
        copy = Card(id: newId(), name: source.name, cardType: source.cardType, tier: source.tier, attack: source.attack,
                    defense: source.defense, effectTarget: source.effectTarget, effectAction: source.effectAction,
                    effectValue: source.effectValue, effectDescription: source.effectDescription, cost: source.cost,
                    imageFocus: source.imageFocus)
        cardsById[copy.id] = copy
        cardOwner[copy.id] = uid
        images[copy.id] = images[id]
        return try ownedCard(copy.id)
    }

    // MARK: Decks

    private func ownedDeck(_ id: Int) throws -> MockDeck {
        let uid = try currentUserId()
        guard let deck = decksById[id], deck.ownerId == uid else { throw fail(404, "not_found", "見つかりません") }
        return deck
    }

    private func serialize(_ deck: MockDeck, withCards: Bool) -> Deck {
        let cards = deck.cardIds.compactMap { id -> Card? in
            guard var c = cardsById[id] else { return nil }
            c.imageUrl = images[id]?.absoluteString
            c.costResource = c.isMonster ? "cost" : "mana"
            return c
        }
        let monsters = cards.filter(\.isMonster).count
        let spells = cards.filter(\.isSpell).count
        let t300 = cards.filter { $0.isMonster && $0.tier == 300 }.count
        let r = Self.rulesValue.deck
        var violations: [String] = []
        if cards.count > r.maxCards { violations.append("デッキは\(r.maxCards)枚までです") }
        if monsters < r.minMonster { violations.append("モンスターが\(r.minMonster)枚未満です") }
        if spells < r.minSpell { violations.append("魔法が\(r.minSpell)枚未満です") }
        if t300 > r.maxTier300 { violations.append("300族モンスターは\(r.maxTier300)枚までです") }
        return Deck(id: deck.id, name: deck.name, totalCount: cards.count, monsterCount: monsters, spellCount: spells,
                    tier300Count: t300, validForBattle: violations.isEmpty, ruleViolations: violations,
                    cardIds: deck.cardIds, cards: withCards ? cards : nil)
    }

    func decks() async throws -> [Deck] {
        await latency()
        let uid = try currentUserId()
        return decksById.values.filter { $0.ownerId == uid }.sorted { $0.id < $1.id }.map { serialize($0, withCards: false) }
    }

    func deck(id: Int) async throws -> Deck {
        await latency()
        return serialize(try ownedDeck(id), withCards: true)
    }

    func createDeck(name: String) async throws -> Deck {
        await latency()
        let uid = try currentUserId()
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw fail(422, "validation_failed", "デッキ名を入力してください") }
        let deck = MockDeck(id: newId(), ownerId: uid, name: trimmed, cardIds: [])
        decksById[deck.id] = deck
        return serialize(deck, withCards: true)
    }

    func renameDeck(id: Int, name: String) async throws -> Deck {
        await latency()
        var deck = try ownedDeck(id)
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { throw fail(422, "validation_failed", "デッキ名を入力してください") }
        deck.name = trimmed
        decksById[id] = deck
        return serialize(deck, withCards: true)
    }

    func deleteDeck(id: Int) async throws {
        await latency()
        _ = try ownedDeck(id)
        decksById[id] = nil
    }

    func addCard(deckId: Int, cardId: Int) async throws -> Deck {
        await latency()
        var deck = try ownedDeck(deckId)
        let card = try ownedCard(cardId)
        if deck.cardIds.contains(cardId) { throw fail(422, "already_in_deck", "すでにデッキに入っています") }
        if deck.cardIds.count >= Self.rulesValue.deck.maxCards { throw fail(422, "deck_full", "デッキは\(Self.rulesValue.deck.maxCards)枚までです") }
        if card.isMonster && card.tier == 300 {
            let count = deck.cardIds.compactMap { cardsById[$0] }.filter { $0.isMonster && $0.tier == 300 }.count
            if count >= Self.rulesValue.deck.maxTier300 { throw fail(422, "tier_300_limit", "300族モンスターは2枚までです") }
        }
        deck.cardIds.append(cardId)
        decksById[deckId] = deck
        return serialize(deck, withCards: true)
    }

    func removeCard(deckId: Int, cardId: Int) async throws -> Deck {
        await latency()
        var deck = try ownedDeck(deckId)
        deck.cardIds.removeAll { $0 == cardId }
        decksById[deckId] = deck
        return serialize(deck, withCards: true)
    }

    // MARK: Lobby

    static let deckRuleMessage = "このデッキは対戦ルールを満たしていません（モンスター5枚以上・魔法5枚以上・300族2枚まで・25枚以内）"

    func startCPUGame(deckId: Int, difficulty: String) async throws -> GameState {
        await latency()
        let uid = try currentUserId()
        guard ["easy", "mid", "hard"].contains(difficulty) else { throw fail(422, "invalid_difficulty", "難易度が正しくありません") }
        let deck = try ownedDeck(deckId)
        guard let cpuDeck = cpuDecks[difficulty]?.randomElement() else { throw fail(503, "cpu_deck_missing", "CPUデッキがありません") }
        let game = MockGame(id: newId(), hostId: uid, mode: "cpu", difficulty: difficulty, cards: cardsById,
                            hostName: users.first { $0.user.id == uid }?.user.displayName ?? "プレイヤー")
        game.start(playerDeck: deck.cardIds, cpuDeck: cpuDeck)
        games[game.id] = game
        return game.serialize()
    }

    func createRoom(deckId: Int) async throws -> GameState {
        await latency()
        let uid = try currentUserId()
        let deck = try ownedDeck(deckId)
        guard serialize(deck, withCards: false).validForBattle else { throw fail(422, "deck_invalid", Self.deckRuleMessage) }
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let game = MockGame(id: newId(), hostId: uid, mode: "online", difficulty: nil, cards: cardsById,
                            hostName: users.first { $0.user.id == uid }?.user.displayName ?? "プレイヤー")
        game.status = "waiting"
        game.roomCode = String((0..<4).map { _ in chars.randomElement()! })
        game.hostDeck = deck.cardIds
        game.guestDeck = cpuDecks["mid"]?.randomElement() ?? deck.cardIds
        game.guestName = "ルナ"
        games[game.id] = game
        return game.serialize()
    }

    func joinRoom(code: String, deckId: Int) async throws -> GameState {
        await latency()
        let uid = try currentUserId()
        let normalized = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard normalized.count == 4 else { throw fail(404, "room_not_found", "ルームが見つかりません。コードを確認してください") }
        if games.values.contains(where: { $0.roomCode == normalized && $0.hostId == uid && $0.status == "waiting" }) {
            throw fail(422, "own_room", "自分で作った部屋には参加できません")
        }
        let deck = try ownedDeck(deckId)
        guard serialize(deck, withCards: false).validForBattle else { throw fail(422, "deck_invalid", Self.deckRuleMessage) }
        let game = MockGame(id: newId(), hostId: uid, mode: "online", difficulty: nil, cards: cardsById,
                            hostName: users.first { $0.user.id == uid }?.user.displayName ?? "プレイヤー")
        game.guestName = "ルナ"
        game.start(playerDeck: deck.cardIds, cpuDeck: cpuDecks["mid"]?.randomElement() ?? deck.cardIds)
        games[game.id] = game
        return game.serialize()
    }

    func randomMatch(deckId: Int) async throws -> GameState {
        await latency()
        let uid = try currentUserId()
        let deck = try ownedDeck(deckId)
        guard serialize(deck, withCards: false).validForBattle else { throw fail(422, "deck_invalid", Self.deckRuleMessage) }
        // Igual ao servidor: se já estou procurando, volta a mesma sala (com o deck desta chamada).
        if let mine = games.values.first(where: { $0.hostId == uid && $0.status == "waiting" && $0.matchmaking }) {
            mine.hostDeck = deck.cardIds
            return mine.serialize()
        }
        let game = MockGame(id: newId(), hostId: uid, mode: "online", difficulty: nil, cards: cardsById,
                            hostName: users.first { $0.user.id == uid }?.user.displayName ?? "プレイヤー")
        game.status = "waiting"
        game.matchmaking = true
        game.hostDeck = deck.cardIds
        game.guestDeck = cpuDecks["mid"]?.randomElement() ?? deck.cardIds
        game.guestName = "ルナ"
        games[game.id] = game
        return game.serialize()
    }

    func closeRoom(id: Int) async throws {
        await latency()
        let uid = try currentUserId()
        guard let game = games[id], game.hostId == uid, game.status == "waiting" else {
            throw fail(409, "cannot_close", "この部屋は閉じられません")
        }
        games[id] = nil
    }

    func currentGame() async throws -> GameState? {
        await latency()
        let uid = try currentUserId()
        return games.values.filter { $0.hostId == uid && ($0.status == "in_progress" || $0.status == "waiting") }
            .max { $0.id < $1.id }?.serialize()
    }

    func recentGames() async throws -> [GameSummary] {
        await latency()
        let uid = try currentUserId()
        return Array((history[uid] ?? []).prefix(20))
    }

    // MARK: Partida

    private func ownedGame(_ id: Int) throws -> MockGame {
        let uid = try currentUserId()
        guard let game = games[id], game.hostId == uid else { throw fail(404, "not_found", "見つかりません") }
        return game
    }

    func game(id: Int) async throws -> GameState {
        await latency()
        return try ownedGame(id).serialize()
    }

    func poll(id: Int) async throws -> PollResponse {
        let game = try ownedGame(id)
        game.simulateOnline()
        recordIfFinished(game)
        return PollResponse(version: game.versionString, status: game.status, isMyTurn: game.acting(.player), cpuTurn: game.cpuTurnFlag)
    }

    func perform(_ action: GameAction, gameId: Int) async throws -> GameState {
        await latency()
        let game = try ownedGame(gameId)
        if case .surrender = action {} else if case .cpuStep = action {
            guard game.mode == "cpu" else { throw fail(422, "not_cpu_game", "CPU戦ではありません") }
        } else {
            guard game.status == "in_progress" else { throw fail(409, "game_not_in_progress", "対戦は終了しています") }
            guard game.state.turn == .player else { throw fail(409, "not_your_turn", "相手のターンです") }
        }
        guard game.status == "in_progress" else { throw fail(409, "game_not_in_progress", "対戦は終了しています") }

        switch action {
        case .playCard(let id): game.playCard(.player, id)
        case .selectSpell(let id): game.selectSpell(.player, id)
        case .confirmSpellTarget(let i): game.confirmSpellTarget(.player, i)
        case .cancelSpell: game.cancelSpell(.player)
        case .selectAttacker(let i): game.selectAttacker(.player, i)
        case .confirmAttackTarget(let i): game.confirmAttackTarget(.player, i)
        case .cancelAttack: game.cancelAttack(.player)
        case .endTurn: game.endTurn(.player)
        case .cpuStep: game.cpuStep()
        case .surrender: game.surrender(.player)
        }
        recordIfFinished(game)
        return game.serialize()
    }

    private func recordIfFinished(_ game: MockGame) {
        guard game.status == "finished", !game.recorded else { return }
        game.recorded = true
        let summary = GameSummary(
            id: game.id, mode: game.mode, difficulty: game.difficulty,
            opponentName: game.mode == "cpu" ? "CPU" : (game.guestName ?? "プレイヤー"),
            result: game.state.winner == .player ? "win" : "lose",
            finishedAt: ISO8601DateFormatter().string(from: .now)
        )
        history[game.hostId, default: []].insert(summary, at: 0)
    }

    // MARK: Dados iniciais

    private func makeMonster(_ name: String, _ tier: Int, _ atk: Int) -> Card {
        Card(id: newId(), name: name, cardType: .monster, tier: tier, attack: atk, defense: tier - atk,
             cost: Self.rulesValue.monsterCost(tier: tier))
    }

    private func makeSpell(_ name: String, _ target: String, _ action: String, _ value: Int?) -> Card {
        let r = Self.rulesValue
        return Card(id: newId(), name: name, cardType: .spell, effectTarget: target, effectAction: action,
                    effectValue: r.needsValue(action) ? value : nil,
                    effectDescription: r.describe(target: target, action: action, value: value),
                    cost: r.spellCost(target: target, action: action))
    }

    private func starterSet() -> [Card] {
        [
            makeMonster("蒼焔のドラゴン", 300, 250), makeMonster("鋼鉄の騎士", 200, 100), makeMonster("森の精霊", 100, 60),
            makeMonster("影の暗殺者", 150, 130), makeMonster("岩の巨人", 200, 50), makeMonster("紅蓮の獅子", 200, 140),
            makeMonster("氷結の番人", 150, 40), makeMonster("風の射手", 100, 80), makeMonster("雷鳴の鷲", 150, 100),
            makeMonster("古竜の王", 300, 180), makeMonster("夜の狼", 100, 70),
            makeSpell("雷刃の呪文", "enemy_monster", "damage", 100), makeSpell("癒しの光", "self_player", "heal", 200),
            makeSpell("嵐の大魔法", "enemy_all_monster", "damage", 50), makeSpell("滅びの宣告", "enemy_monster", "destroy", nil),
            makeSpell("力の祝福", "self_monster", "atk_up", 100), makeSpell("呪いの霧", "enemy_monster", "atk_down", 80),
            makeSpell("火球", "enemy_player", "damage", 150), makeSpell("再生の雫", "self_monster", "heal", 100),
        ]
    }

    @discardableResult
    private func giveStarterCards(to uid: Int) -> [Card] {
        let set = starterSet()
        for card in set { cardsById[card.id] = card; cardOwner[card.id] = uid }
        let monsters = set.filter(\.isMonster).map(\.id)
        let spells = set.filter(\.isSpell).map(\.id)
        let fire = MockDeck(id: newId(), ownerId: uid, name: "炎の軍勢", cardIds: Array(monsters.prefix(8)) + Array(spells.prefix(6)))
        let ice = MockDeck(id: newId(), ownerId: uid, name: "氷結の守り", cardIds: Array(monsters.suffix(6)) + Array(spells.suffix(5)))
        let draft = MockDeck(id: newId(), ownerId: uid, name: "試作デッキ", cardIds: [monsters[2], monsters[7], spells[0]])
        for d in [fire, ice, draft] { decksById[d.id] = d }
        return set
    }

    private func seed() {
        let demo = User(id: newId(), email: "demo@arcana.app", username: "アルカナ使い", createdAt: "2026-12-01T09:00:00Z")
        users.append(MockUser(user: demo, password: "password"))
        giveStarterCards(to: demo.id)
        history[demo.id] = [
            GameSummary(id: 1, mode: "cpu", difficulty: "hard", opponentName: "CPU", result: "win", finishedAt: "2026-12-20T09:00:00Z"),
            GameSummary(id: 2, mode: "online", difficulty: nil, opponentName: "ルナ", result: "lose", finishedAt: "2026-12-19T21:30:00Z"),
        ]

        // Decks da CPU (pool próprio, dono = CPU)
        for difficulty in ["easy", "mid", "hard"] {
            var list: [[Int]] = []
            for _ in 0..<2 {
                let set = starterSet()
                for card in set { cardsById[card.id] = card; cardOwner[card.id] = Self.cpuUserId }
                let monsters = set.filter(\.isMonster).shuffled()
                let spells = set.filter(\.isSpell).shuffled()
                let count = difficulty == "easy" ? (7, 5) : (difficulty == "mid" ? (9, 6) : (11, 8))
                list.append(Array(monsters.prefix(count.0).map(\.id)) + Array(spells.prefix(count.1).map(\.id)))
            }
            cpuDecks[difficulty] = list
        }
    }
}

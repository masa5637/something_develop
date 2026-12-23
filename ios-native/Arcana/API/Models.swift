import Foundation

// Modelos da API /api/v1 (contrato em docs/arcana/api/masa-api-v1-ja.md).
// As chaves chegam em snake_case e são convertidas por JSONDecoder.keyDecodingStrategy.

struct User: Codable, Equatable, Sendable {
    let id: Int
    let email: String
    let username: String?
    var createdAt: String?

    var displayName: String { (username?.isEmpty == false ? username! : nil) ?? "プレイヤー" }
}

struct AuthResponse: Codable, Sendable {
    let token: String
    let tokenType: String
    let expiresAt: String?
    let user: User
}

enum CardType: String, Codable, Sendable, CaseIterable {
    case monster, spell
}

struct Card: Codable, Identifiable, Equatable, Hashable, Sendable {
    let id: Int
    var name: String
    var cardType: CardType
    var tier: Int?
    var attack: Int?
    var defense: Int?
    var effectTarget: String?
    var effectAction: String?
    var effectValue: Int?
    var effectDescription: String?
    var cost: Int
    var imageUrl: String?
    /// "cost" (monstro: invocar gasta custo) ou "mana" (magia: ativar gasta mana).
    var costResource: String? = nil
    /// Parte da imagem que aparece no quadro da carta.
    var imageFocus: ImageFocus? = nil

    var isMonster: Bool { cardType == .monster }
    var isSpell: Bool { cardType == .spell }
    /// Magia paga com mana; monstro paga com custo.
    var paysWithMana: Bool { costResource.map { $0 == "mana" } ?? isSpell }
    var focus: ImageFocus { imageFocus ?? .center }

    /// Runa mostrada na arte quando não há imagem: o primeiro kanji do nome.
    var rune: String {
        if let kanji = name.first(where: { ch in
            ch.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
        }) {
            return String(kanji)
        }
        return name.first.map(String.init) ?? "?"
    }

    var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}

/// Parte da imagem a mostrar (image_focus): x / y em % (0 a 100) ficam no centro
/// do quadro, zoom de 1 a 3. Mesma regra da Web (object-position + scale).
struct ImageFocus: Codable, Equatable, Hashable, Sendable {
    var x: Double = 50
    var y: Double = 50
    var zoom: Double = 1

    static let center = ImageFocus()
    static let maxZoom = 3.0
}

/// Dados para criar ou editar uma carta (mesmos parâmetros do card_params do Rails).
struct CardInput: Codable, Sendable, Equatable {
    var name = ""
    var cardType: CardType = .monster
    var tier: Int? = 200
    var attack: Int? = 100
    var defense: Int? = 100
    var effectTarget: String? = "enemy_monster"
    var effectAction: String? = "damage"
    var effectValue: Int? = 100
    var imageX: Double = 50
    var imageY: Double = 50
    var imageZoom: Double = 1

    var focus: ImageFocus {
        get { ImageFocus(x: imageX, y: imageY, zoom: imageZoom) }
        set { imageX = newValue.x; imageY = newValue.y; imageZoom = newValue.zoom }
    }

    init() {}

    init(card: Card) {
        name = card.name
        cardType = card.cardType
        tier = card.tier
        attack = card.attack
        defense = card.defense
        effectTarget = card.effectTarget
        effectAction = card.effectAction
        effectValue = card.effectValue
        focus = card.focus
    }

    /// Envia só os campos do tipo escolhido.
    var cleaned: CardInput {
        var copy = self
        if cardType == .monster {
            copy.effectTarget = nil; copy.effectAction = nil; copy.effectValue = nil
        } else {
            copy.tier = nil; copy.attack = nil; copy.defense = nil
        }
        return copy
    }
}

struct Deck: Codable, Identifiable, Equatable, Hashable, Sendable {
    let id: Int
    var name: String
    var totalCount: Int
    var monsterCount: Int
    var spellCount: Int
    var tier300Count: Int
    var validForBattle: Bool
    var ruleViolations: [String]
    var cardIds: [Int]
    var cards: [Card]?
}

// MARK: - Regras (GET /api/v1/rules)

struct Rules: Codable, Sendable {
    struct CardRules: Codable, Sendable {
        let tiers: [Int]
        let maxCost: Int
        let maxEffectValue: Int
        let monsterCosts: [String: Int]
        let effectTargets: [String: String]
        let targetCosts: [String: Int]
        let effectActions: [String: String]
        let actionCosts: [String: Int]
        let actionsRequireValue: [String]
        let singleTargetEffects: [String]
    }
    struct DeckRules: Codable, Sendable {
        let maxCards: Int
        let minMonster: Int
        let minSpell: Int
        let maxTier300: Int
    }
    struct GameRules: Codable, Sendable {
        let playerStartHp: Int
        let cpuStartHp: Int
        let handSize: Int
        let fieldLimit: Int
        let startCost: Int
        let costRefundRate: Double
        var startMana: Int? = nil
        var maxMana: Int? = nil
        var manaPerKill: Int? = nil
    }
    struct Difficulty: Codable, Sendable, Hashable {
        let key: String
        let label: String
    }

    let card: CardRules
    let deck: DeckRules
    let game: GameRules
    let difficulties: [Difficulty]

    // Ordem fixa para mostrar na tela (o JSON de dicionário não garante ordem).
    static let targetOrder = ["enemy_monster", "enemy_all_monster", "self_monster", "enemy_player", "self_player"]
    static let actionOrder = ["destroy", "damage", "heal", "atk_up", "atk_down"]

    func monsterCost(tier: Int) -> Int { card.monsterCosts[String(tier)] ?? 1 }

    func spellCost(target: String?, action: String?) -> Int {
        (target.flatMap { card.targetCosts[$0] } ?? 0) + (action.flatMap { card.actionCosts[$0] } ?? 0)
    }

    func needsValue(_ action: String?) -> Bool {
        action.map { card.actionsRequireValue.contains($0) } ?? false
    }

    func describe(target: String?, action: String?, value: Int?) -> String {
        let t = target.flatMap { card.effectTargets[$0] } ?? ""
        let a = action.flatMap { card.effectActions[$0] } ?? ""
        if needsValue(action) { return "\(t)に\(value ?? 0)の\(a)" }
        return "\(t)を\(a)"
    }
}

// MARK: - Partidas

struct GameSummary: Codable, Identifiable, Sendable {
    let id: Int
    let mode: String
    let difficulty: String?
    let opponentName: String
    let result: String
    let finishedAt: String?

    var won: Bool { result == "win" }
}

struct PollResponse: Codable, Sendable, Equatable {
    let version: String
    let status: String
    let isMyTurn: Bool?
    let cpuTurn: Bool?
}

struct HandEntry: Codable, Sendable, Identifiable, Equatable {
    let card: Card
    let playable: Bool
    let action: String
    var id: Int { card.id }
}

struct FieldMonster: Codable, Sendable, Identifiable, Equatable {
    let index: Int
    let card: Card
    let currentHp: Int
    let maxHp: Int
    let atk: Int
    let baseAtk: Int
    let def: Int
    let attacked: Bool
    var id: String { "\(card.id)-\(index)" }
}

struct PlayerState: Codable, Sendable, Equatable {
    let name: String
    let avatarLabel: String
    let hp: Int
    let maxHp: Int
    let cost: Int
    let maxCost: Int
    /// Mana, usada para magias (servidores antigos não mandam).
    var mana: Int? = nil
    var maxMana: Int? = nil
    let deckCount: Int
    let handCount: Int
    var hand: [HandEntry]?
    let field: [FieldMonster]
}

struct PendingState: Codable, Sendable, Equatable {
    let spell: Card?
    let spellTarget: String?
    let attackerIndex: Int?
}

struct LastEvent: Codable, Sendable, Equatable {
    let type: String       // summon / attack / direct
    let actor: String      // me / opponent
    let index: Int?
    let target: Int?
}

struct GameState: Codable, Sendable, Equatable, Identifiable {
    let id: Int
    let mode: String
    var difficulty: String?
    let status: String
    let version: String
    var roomCode: String?
    var matchmaking: Bool?
    var turnCount: Int?
    var isMyTurn: Bool?
    var canAttackThisTurn: Bool?
    var cpuTurn: Bool?
    var winner: String?
    var me: PlayerState?
    var opponent: PlayerState?
    var pending: PendingState?
    var lastEvent: LastEvent?
    var log: [String]?

    var isWaiting: Bool { status == "waiting" }
    var isInProgress: Bool { status == "in_progress" }
    var isFinished: Bool { status == "finished" }
    var myTurn: Bool { isMyTurn ?? false }
    var isMatchmaking: Bool { matchmaking ?? false }
}

/// Resposta de erro: { "error": { "code", "message", "details" } }
struct APIErrorBody: Codable, Sendable {
    struct Inner: Codable, Sendable {
        let code: String
        let message: String
        let details: Details?
    }
    struct Details: Codable, Sendable {
        let messages: [String]?
    }
    let error: Inner
}

struct APIError: Error, LocalizedError, Sendable, Equatable {
    let status: Int
    let code: String
    let message: String

    var errorDescription: String? { message }

    static let network = APIError(status: 0, code: "network", message: "サーバーにつながりません。通信環境を確認してください。")
    static let decoding = APIError(status: 0, code: "decoding", message: "サーバーの応答を読み込めませんでした。")
    static let unauthorized = APIError(status: 401, code: "unauthorized", message: "ログインの有効期限が切れました。もう一度ログインしてください。")
}

/// Ações de jogo (rotas member de /api/v1/games/:id).
enum GameAction: Sendable {
    case playCard(Int)
    case selectSpell(Int)
    case confirmSpellTarget(Int)
    case cancelSpell
    case selectAttacker(Int)
    case confirmAttackTarget(Int)
    case cancelAttack
    case endTurn
    case cpuStep
    case surrender

    var path: String {
        switch self {
        case .playCard: "play_card"
        case .selectSpell: "select_spell"
        case .confirmSpellTarget: "confirm_spell_target"
        case .cancelSpell: "cancel_spell"
        case .selectAttacker: "select_attacker"
        case .confirmAttackTarget: "confirm_attack_target"
        case .cancelAttack: "cancel_attack"
        case .endTurn: "end_turn"
        case .cpuStep: "cpu_step"
        case .surrender: "surrender"
        }
    }

    var body: [String: Int] {
        switch self {
        case .playCard(let id), .selectSpell(let id): ["card_id": id]
        case .confirmSpellTarget(let i), .confirmAttackTarget(let i): ["target_index": i]
        case .selectAttacker(let i): ["attacker_index": i]
        default: [:]
        }
    }
}

import Foundation

/// Motor da partida do servidor simulado: tradução direta de app/models/game.rb.
/// "player" é sempre quem usa o app; "cpu" é a CPU ou o jogador online simulado.
final class MockGame {
    enum Side: String { case player, cpu
        var foe: Side { self == .player ? .cpu : .player }
    }

    struct FieldEntry { var cardId: Int; var currentHp: Int; var attacked: Bool; var atkBonus: Int }
    struct LogEntry { var t: String; var s: Side?; var h: String?; var o: Side? }
    struct Event { var type: String; var side: Side; var index: Int?; var target: Int? }

    struct State {
        var turnCount = 1
        var hp: [Side: Int] = [.player: 2000, .cpu: 2000]
        var cost: [Side: Int] = [.player: 3, .cpu: 3]
        var mana: [Side: Int] = [.player: 1, .cpu: 1]
        var deck: [Side: [Int]] = [:]
        var hand: [Side: [Int]] = [:]
        var field: [Side: [FieldEntry]] = [.player: [], .cpu: []]
        var pendingSpellId: Int?
        var pendingAttackerIndex: Int?
        var cpuPhase: String?
        var lastEvent: Event?
        var winner: Side?
        var turn: Side = .player
        var log: [LogEntry] = []
    }

    static let startHP = 2000, handSize = 5, fieldLimit = 5, startCost = 3, maxCost = 10
    static let refundRate = 0.5
    // Mana (PR #11 do masa): magias são ativadas com mana, não com custo.
    static let startMana = 1, maxMana = 10, manaPerKill = 1

    let id: Int
    let hostId: Int
    let mode: String
    let difficulty: String?
    let cards: [Int: Card]
    let hostName: String
    var guestName: String?
    var status = "in_progress"
    var roomCode: String?
    var matchmaking = false
    var hostDeck: [Int] = []
    var guestDeck: [Int] = []
    var state = State()
    var version = 0
    var recorded = false
    private var waitingPolls = 0
    private var onlineTicks = 0

    init(id: Int, hostId: Int, mode: String, difficulty: String?, cards: [Int: Card], hostName: String) {
        self.id = id
        self.hostId = hostId
        self.mode = mode
        self.difficulty = difficulty
        self.cards = cards
        self.hostName = hostName
    }

    var versionString: String { "v\(version)" }
    private func save() { version += 1 }
    private func card(_ id: Int) -> Card {
        var c = cards[id]!
        c.costResource = c.isMonster ? "cost" : "mana"
        return c
    }

    func start(playerDeck: [Int], cpuDeck: [Int]) {
        var p = playerDeck.shuffled(), c = cpuDeck.shuffled()
        let first: Side = Bool.random() ? .player : .cpu
        state = State()
        state.hand[.player] = Array(p.prefix(Self.handSize)); p.removeFirst(min(Self.handSize, p.count))
        state.hand[.cpu] = Array(c.prefix(Self.handSize)); c.removeFirst(min(Self.handSize, c.count))
        state.deck[.player] = p
        state.deck[.cpu] = c
        state.turn = first
        state.log = [LogEntry(t: "{a}が先攻です！", s: first)]
        if first == .cpu { state.cpuPhase = "start" }
        status = "in_progress"
        roomCode = nil
        matchmaking = false
        save()
    }

    // MARK: Leitura

    func acting(_ side: Side) -> Bool { status == "in_progress" && state.turn == side }
    var cpuTurnFlag: Bool { mode == "cpu" && status == "in_progress" && state.turn == .cpu }
    func canAfford(_ side: Side, _ c: Card) -> Bool {
        c.isSpell ? c.cost <= state.mana[side, default: 0] : c.cost <= state.cost[side, default: 0]
    }

    private func addLog(_ text: String, _ side: Side? = nil, hide: String? = nil, only: Side? = nil) {
        state.log.append(LogEntry(t: text, s: side, h: hide, o: only))
        if state.log.count > 30 { state.log.removeFirst(state.log.count - 30) }
    }

    func logLines(_ viewer: Side) -> [String] {
        state.log.compactMap { e in
            if let o = e.o, o != viewer { return nil }
            let text = (e.s != nil && e.s != viewer && e.h != nil) ? e.h! : e.t
            return text.replacingOccurrences(of: "{a}", with: e.s == viewer ? "あなた" : "相手")
        }
    }

    // MARK: Ações do jogador

    func playCard(_ side: Side, _ cardId: Int) {
        guard acting(side), state.hand[side, default: []].contains(cardId) else { return }
        let c = card(cardId)
        guard c.isMonster else { return selectSpell(side, cardId) }
        if state.field[side, default: []].count >= Self.fieldLimit {
            addLog("モンスターゾーンがいっぱいです", only: side); return save()
        }
        guard canAfford(side, c) else {
            addLog("コストが足りません（必要 \(c.cost) / 現在 \(state.cost[side, default: 0])）", only: side); return save()
        }
        state.cost[side, default: 0] -= c.cost
        state.field[side, default: []].append(FieldEntry(cardId: c.id, currentHp: c.tier ?? 100, attacked: false, atkBonus: 0))
        state.hand[side]?.removeAll { $0 == cardId }
        state.lastEvent = Event(type: "summon", side: side, index: state.field[side]!.count - 1)
        addLog("{a}が\(c.name)を召喚した！（コスト\(c.cost)）", side)
        save()
    }

    func selectAttacker(_ side: Side, _ index: Int) {
        guard acting(side), state.turnCount != 1 else { return }
        guard let attacker = state.field[side]?[safe: index], !attacker.attacked else { return }
        if state.field[side.foe, default: []].isEmpty {
            attack(side, index)
        } else {
            state.pendingAttackerIndex = index
            save()
        }
    }

    func confirmAttackTarget(_ side: Side, _ target: Int) {
        guard acting(side), let attacker = state.pendingAttackerIndex else { return }
        state.pendingAttackerIndex = nil
        attack(side, attacker, target)
        save()
    }

    func cancelAttack(_ side: Side) {
        guard acting(side) else { return }
        state.pendingAttackerIndex = nil
        save()
    }

    func attack(_ side: Side, _ attackerIndex: Int, _ targetIndex: Int? = nil) {
        guard acting(side), state.turnCount != 1 else { return }
        let foe = side.foe
        guard let attacker = state.field[side]?[safe: attackerIndex], !attacker.attacked else { return }
        let aCard = card(attacker.cardId)
        let power = max((aCard.attack ?? 0) + attacker.atkBonus, 0)

        if state.field[foe, default: []].isEmpty {
            state.hp[foe, default: 0] -= power
            addLog("{a}の\(aCard.name)が直接攻撃！ \(power)ダメージ！", side)
            state.lastEvent = Event(type: "direct", side: side, index: attackerIndex)
        } else {
            guard let targetIndex, let target = state.field[foe]?[safe: targetIndex] else { return }
            let tCard = card(target.cardId)
            let damage = max(power - (tCard.defense ?? 0), 0)
            state.field[foe]![targetIndex].currentHp -= damage
            addLog("{a}の\(aCard.name)が\(tCard.name)を攻撃！ \(damage)ダメージ！", side)
            var survived: Int? = targetIndex
            if state.field[foe]![targetIndex].currentHp <= 0 {
                addLog("\(tCard.name)は破壊された！")
                state.field[foe]!.remove(at: targetIndex)
                refundCost(foe, tCard)
                gainManaForKill(side)
                survived = nil
            }
            state.lastEvent = Event(type: "attack", side: side, index: attackerIndex, target: survived)
        }
        state.field[side]![attackerIndex].attacked = true
        save()
        checkFinish()
    }

    func endTurn(_ side: Side) {
        guard acting(side) else { return }
        let next = side.foe
        state.pendingSpellId = nil
        state.pendingAttackerIndex = nil
        state.lastEvent = nil
        for i in state.field[side, default: []].indices { state.field[side]![i].attacked = false }
        state.turnCount += 1
        state.turn = next
        if next == .cpu { state.cpuPhase = "start" } else { beginTurn(next) }
        save()
    }

    func surrender(_ side: Side) {
        guard status == "in_progress" else { return }
        state.hp[side] = 0
        addLog("{a}は降参した", side)
        save()
        checkFinish()
    }

    // MARK: Magia

    func selectSpell(_ side: Side, _ cardId: Int) {
        guard acting(side), state.hand[side, default: []].contains(cardId) else { return }
        let c = card(cardId)
        guard c.isSpell else { return }
        guard canAfford(side, c) else {
            addLog("マナが足りません（必要 \(c.cost) / 現在 \(state.mana[side, default: 0])）", only: side); return save()
        }
        if c.effectTarget == "enemy_monster" || c.effectTarget == "self_monster" {
            let fieldSide = c.effectTarget == "enemy_monster" ? side.foe : side
            if state.field[fieldSide, default: []].isEmpty {
                addLog("対象にできるモンスターがいません", only: side); return save()
            }
            state.pendingSpellId = cardId
            save()
        } else {
            castSpell(side, c)
        }
    }

    func confirmSpellTarget(_ side: Side, _ target: Int) {
        guard acting(side), let id = state.pendingSpellId else { return }
        let c = card(id)
        guard state.hand[side, default: []].contains(id), canAfford(side, c) else { return }
        castSpell(side, c, target)
    }

    func cancelSpell(_ side: Side) {
        guard acting(side) else { return }
        state.pendingSpellId = nil
        save()
    }

    private func castSpell(_ side: Side, _ c: Card, _ target: Int? = nil) {
        state.mana[side, default: 0] -= c.cost
        state.lastEvent = nil
        addLog("{a}が\(c.name)を発動した！（マナ\(c.cost)）", side)
        let value = c.effectValue ?? 0
        switch c.effectTarget {
        case "enemy_monster": applyToMonster(c, side.foe, target, value, caster: side)
        case "self_monster": applyToMonster(c, side, target, value, caster: side)
        case "enemy_all_monster":
            for i in stride(from: state.field[side.foe, default: []].count - 1, through: 0, by: -1) {
                applyToMonster(c, side.foe, i, value, caster: side)
            }
        case "enemy_player": applyToPlayer(c, side.foe, value)
        case "self_player": applyToPlayer(c, side, value)
        default: break
        }
        state.hand[side]?.removeAll { $0 == c.id }
        state.pendingSpellId = nil
        save()
        checkFinish()
    }

    private func applyToMonster(_ c: Card, _ owner: Side, _ index: Int?, _ value: Int, caster: Side) {
        guard let index, let target = state.field[owner]?[safe: index] else { return }
        let tCard = card(target.cardId)
        switch c.effectAction {
        case "destroy":
            state.field[owner]!.remove(at: index)
            addLog("\(tCard.name)は破壊された！")
            refundCost(owner, tCard)
            if owner != caster { gainManaForKill(caster) }
        case "damage":
            state.field[owner]![index].currentHp -= value
            addLog("\(tCard.name)に\(value)ダメージ！")
            if state.field[owner]![index].currentHp <= 0 {
                state.field[owner]!.remove(at: index)
                addLog("\(tCard.name)は破壊された！")
                refundCost(owner, tCard)
                if owner != caster { gainManaForKill(caster) }
            }
        case "heal":
            state.field[owner]![index].currentHp = min(target.currentHp + value, tCard.tier ?? target.currentHp)
            addLog("\(tCard.name)のHPが\(value)回復！")
        case "atk_up":
            state.field[owner]![index].atkBonus += value
            addLog("\(tCard.name)のATKが\(value)上がった！")
        case "atk_down":
            state.field[owner]![index].atkBonus -= value
            addLog("\(tCard.name)のATKが\(value)下がった！")
        default: break
        }
    }

    private func applyToPlayer(_ c: Card, _ target: Side, _ value: Int) {
        switch c.effectAction {
        case "damage":
            state.hp[target, default: 0] -= value
            addLog("{a}に\(value)ダメージ！", target)
        case "heal":
            state.hp[target] = min(state.hp[target, default: 0] + value, Self.startHP)
            addLog("{a}のHPが\(value)回復！", target)
        default: break
        }
    }

    // MARK: CPU (um passo por chamada, como no Rails)

    func cpuStep() {
        guard status == "in_progress", state.turn == .cpu else { return }
        switch state.cpuPhase {
        case "start": cpuPhaseStart()
        case "summon": cpuPhaseSummon()
        case "attack": cpuPhaseAttack()
        default: cpuPhaseEnd()
        }
        save()
        checkFinish()
    }

    /// Na sala online simulada, o "jogador" do outro lado entra e joga sozinho
    /// a cada poll (a API real faz isso pelo outro aparelho).
    func simulateOnline() {
        guard mode == "online" else { return }
        if status == "waiting" {
            waitingPolls += 1
            if waitingPolls >= 3 { start(playerDeck: hostDeck, cpuDeck: guestDeck) }
            return
        }
        guard status == "in_progress", state.turn == .cpu else { return }
        onlineTicks += 1
        if onlineTicks % 1 == 0 { cpuStep() }
    }

    private func beginTurn(_ side: Side) {
        addLog("{a}のターンです", side)
        guard state.turnCount != 1 else { return }
        state.cost[side] = min(state.cost[side, default: 0] + 1, Self.maxCost)
        gainMana(side)
        drawCard(side)
    }

    private func cpuPhaseStart() {
        state.lastEvent = nil
        beginTurn(.cpu)
        state.cpuPhase = "summon"
    }

    private func cpuPhaseSummon() {
        let candidate = state.field[.cpu, default: []].count >= Self.fieldLimit ? nil :
            state.hand[.cpu, default: []].map(card).filter { $0.isMonster && $0.cost <= state.cost[.cpu, default: 0] }.max { $0.cost < $1.cost }
        if let c = candidate {
            state.cost[.cpu, default: 0] -= c.cost
            state.field[.cpu, default: []].append(FieldEntry(cardId: c.id, currentHp: c.tier ?? 100, attacked: false, atkBonus: 0))
            state.hand[.cpu]?.removeAll { $0 == c.id }
            addLog("{a}が\(c.name)を召喚した！（コスト\(c.cost)）", .cpu)
            state.lastEvent = Event(type: "summon", side: .cpu, index: state.field[.cpu]!.count - 1)
        } else {
            state.cpuPhase = "attack"
            cpuPhaseAttack()
        }
    }

    private func cpuPhaseAttack() {
        if state.turnCount == 1 { state.cpuPhase = "end"; return cpuPhaseEnd() }
        guard let index = state.field[.cpu, default: []].firstIndex(where: { !$0.attacked }) else {
            state.cpuPhase = "end"; return cpuPhaseEnd()
        }
        let attacker = state.field[.cpu]![index]
        let aCard = card(attacker.cardId)
        let power = max((aCard.attack ?? 0) + attacker.atkBonus, 0)
        if state.field[.player, default: []].isEmpty {
            state.hp[.player, default: 0] -= power
            addLog("{a}の\(aCard.name)が直接攻撃！ \(power)ダメージ！", .cpu)
            state.lastEvent = Event(type: "direct", side: .cpu, index: index)
        } else {
            let target = state.field[.player]![0]
            let tCard = card(target.cardId)
            let damage = max(power - (tCard.defense ?? 0), 0)
            state.field[.player]![0].currentHp -= damage
            addLog("{a}の\(aCard.name)が\(tCard.name)を攻撃！ \(damage)ダメージ！", .cpu)
            var targetIndex: Int? = 0
            if state.field[.player]![0].currentHp <= 0 {
                addLog("\(tCard.name)は破壊された！")
                state.field[.player]!.removeFirst()
                refundCost(.player, tCard)
                gainManaForKill(.cpu)
                targetIndex = nil
            }
            state.lastEvent = Event(type: "attack", side: .cpu, index: index, target: targetIndex)
        }
        state.field[.cpu]![index].attacked = true
    }

    private func cpuPhaseEnd() {
        for i in state.field[.cpu, default: []].indices { state.field[.cpu]![i].attacked = false }
        for i in state.field[.player, default: []].indices { state.field[.player]![i].attacked = false }
        state.turnCount += 1
        state.turn = .player
        state.cpuPhase = nil
        state.lastEvent = nil
        beginTurn(.player)
    }

    private func refundCost(_ side: Side, _ c: Card) {
        let amount = Int((Double(c.cost) * Self.refundRate).rounded(.down))
        guard amount > 0 else { return }
        state.cost[side] = min(state.cost[side, default: 0] + amount, Self.maxCost)
        addLog("{a}のコストが\(amount)回復した", side)
    }

    private func gainMana(_ side: Side, _ amount: Int = 1) {
        state.mana[side] = min(state.mana[side, default: Self.startMana] + amount, Self.maxMana)
    }

    /// Quem destrói um monstro (por ataque ou magia) ganha mana.
    private func gainManaForKill(_ side: Side) {
        let before = state.mana[side, default: Self.startMana]
        gainMana(side, Self.manaPerKill)
        let gained = state.mana[side, default: 0] - before
        if gained > 0 { addLog("{a}のマナが\(gained)増えた", side) }
    }

    private func checkFinish() {
        guard status != "finished" else { return }
        guard let loser = [Side.player, .cpu].first(where: { state.hp[$0, default: 0] <= 0 }) else { return }
        status = "finished"
        state.winner = loser.foe
        addLog("{a}の勝利！", loser.foe)
        save()
    }

    private func drawCard(_ side: Side) {
        guard var deck = state.deck[side], !deck.isEmpty else { return }
        let drawn = deck.removeFirst()
        state.deck[side] = deck
        state.hand[side, default: []].append(drawn)
        addLog("{a}は\(card(drawn).name)をドローした", side, hide: "{a}はカードをドローした")
    }

    // MARK: Serializer (GameStateSerializer do contrato, visto pelo "player")

    func serialize() -> GameState {
        if status == "waiting" {
            return GameState(id: id, mode: mode, status: status, version: versionString, roomCode: roomCode,
                             matchmaking: matchmaking)
        }
        let viewer = Side.player
        let myTurn = acting(viewer)

        func field(_ side: Side) -> [FieldMonster] {
            state.field[side, default: []].enumerated().map { i, f in
                let c = card(f.cardId)
                return FieldMonster(index: i, card: c, currentHp: f.currentHp, maxHp: c.tier ?? f.currentHp,
                                    atk: (c.attack ?? 0) + f.atkBonus, baseAtk: c.attack ?? 0, def: c.defense ?? 0, attacked: f.attacked)
            }
        }

        let hasPending = state.pendingSpellId != nil || state.pendingAttackerIndex != nil
        let hand = state.hand[viewer, default: []].map { id -> HandEntry in
            let c = card(id)
            return HandEntry(card: c, playable: myTurn && !hasPending && canAfford(viewer, c), action: c.isMonster ? "play_card" : "select_spell")
        }

        let foeName = mode == "cpu" ? "CPU" : (guestName ?? "プレイヤー")
        let me = PlayerState(name: hostName, avatarLabel: String(hostName.prefix(1)), hp: state.hp[viewer, default: 0], maxHp: Self.startHP,
                             cost: state.cost[viewer, default: 0], maxCost: Self.maxCost,
                             mana: state.mana[viewer, default: 0], maxMana: Self.maxMana, deckCount: state.deck[viewer, default: []].count,
                             handCount: hand.count, hand: hand, field: field(viewer))
        let opp = PlayerState(name: foeName, avatarLabel: mode == "cpu" ? "敵" : String(foeName.prefix(1)), hp: state.hp[.cpu, default: 0],
                              maxHp: Self.startHP, cost: state.cost[.cpu, default: 0], maxCost: Self.maxCost,
                              mana: state.mana[.cpu, default: 0], maxMana: Self.maxMana,
                              deckCount: state.deck[.cpu, default: []].count, handCount: state.hand[.cpu, default: []].count,
                              hand: nil, field: field(.cpu))

        var pending = PendingState(spell: nil, spellTarget: nil, attackerIndex: nil)
        if myTurn {
            let spell = state.pendingSpellId.map(card)
            pending = PendingState(spell: spell,
                                   spellTarget: spell?.effectTarget == "enemy_monster" ? "opponent" : (spell?.effectTarget == "self_monster" ? "me" : nil),
                                   attackerIndex: state.pendingAttackerIndex)
        }

        let event = state.lastEvent.map { LastEvent(type: $0.type, actor: $0.side == viewer ? "me" : "opponent", index: $0.index, target: $0.target) }

        return GameState(
            id: id, mode: mode, difficulty: difficulty, status: status, version: versionString, roomCode: nil,
            turnCount: state.turnCount, isMyTurn: myTurn, canAttackThisTurn: state.turnCount != 1, cpuTurn: cpuTurnFlag,
            winner: status == "finished" ? (state.winner == viewer ? "me" : "opponent") : nil,
            me: me, opponent: opp, pending: pending, lastEvent: event, log: logLines(viewer)
        )
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}

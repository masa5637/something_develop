import SwiftUI
import UIKit

/// Posição de uma carta no campo, do ponto de vista de quem joga.
struct SlotKey: Hashable {
    enum Side: Hashable { case me, opponent }
    let side: Side
    let index: Int
}

/// Número que sobe e some (dano, cura, ATK).
struct FloatNumber: Identifiable, Equatable {
    enum Anchor: Equatable { case slot(SlotKey), player(SlotKey.Side) }
    enum Kind: Equatable { case damage, heal, buff, debuff, spell }
    let id = UUID()
    let anchor: Anchor
    let text: String
    let kind: Kind
    /// Conta embaixo do número (B04: "ATK 250 − DEF 100 = 150").
    var detail: String? = nil
    var big = false
}

/// Efeito preso a uma carta do campo (frames B02, B04, B05, B07, B08).
enum SlotFX: Equatable {
    case summon
    case hit
    case guarded(atk: Int, def: Int, fromBelow: Bool)
    case spell(strike: Bool)
    case destroy(refund: Int)
}

/// Efeito no avatar do jogador (B06 golpe direto, B07 magia no jogador).
enum PlayerFX: Equatable { case direct, spell }

/// Controla a partida: busca o estado, faz o poll, roda a CPU e encadeia os efeitos
/// visuais antes de mostrar o novo estado (para o jogador ver o ataque acontecer).
@Observable
final class BattleViewModel {
    let gameId: Int
    private let api: ArcanaAPI

    /// Estado que está na tela (fica um passo atrás do servidor enquanto um efeito roda).
    private(set) var display: GameState?
    var error: String?
    private(set) var busy = false
    private(set) var animating = false

    /// Carta da mão escolhida (primeiro toque), antes de confirmar.
    var selectedHandCard: Int?

    // Efeitos em andamento
    private(set) var lunge: [SlotKey: CGFloat] = [:]
    private(set) var shake: Set<SlotKey> = []
    private(set) var shatter: Set<SlotKey> = []
    private(set) var slotFX: [SlotKey: SlotFX] = [:]
    private(set) var playerFX: [SlotKey.Side: PlayerFX] = [:]
    private(set) var floats: [FloatNumber] = []
    private(set) var vignette = false
    private(set) var screenShake = false
    private(set) var spellCast: Card?
    /// Lado que levou o golpe direto (faixa "ダイレクトアタック！" do B06).
    private(set) var directHit: SlotKey.Side?
    private(set) var banner: String?

    func hasFX(_ side: SlotKey.Side) -> Bool {
        slotFX.keys.contains { $0.side == side } || lunge.keys.contains { $0.side == side }
    }

    var reduceMotion = false
    var hapticsOn: Bool { UserDefaults.standard.object(forKey: "hapticsOn") as? Bool ?? true }

    init(gameId: Int, api: ArcanaAPI) {
        self.gameId = gameId
        self.api = api
    }

    // MARK: Ciclo

    func start() async {
        do {
            let state = try await api.game(id: gameId)
            display = state
            if state.isInProgress { showBanner(state.myTurn ? "あなたのターン" : "相手のターン") }
        } catch {
            self.error = (error as? APIError)?.message ?? error.localizedDescription
        }
        await loop()
    }

    /// Poll a cada 2 s; na vez da CPU, um passo a cada 1,4 s (igual ao web).
    private func loop() async {
        while !Task.isCancelled {
            guard let state = display, !state.isFinished else {
                try? await Task.sleep(for: .seconds(1))
                if display?.isFinished == true { return }
                continue
            }
            if state.cpuTurn == true {
                try? await Task.sleep(for: .milliseconds(1400))
                guard !busy, !animating else { continue }
                await perform(.cpuStep, silent: true)
            } else {
                try? await Task.sleep(for: .seconds(2))
                guard !busy, !animating, let current = display else { continue }
                if let poll = try? await api.poll(id: gameId), poll.version != current.version {
                    if let fresh = try? await api.game(id: gameId) { await apply(fresh) }
                }
            }
        }
    }

    // MARK: Ações

    func perform(_ action: GameAction, silent: Bool = false) async {
        // Toque feito enquanto outro pedido ou efeito ainda roda: espera a vez (até 3 s) em vez de perder.
        var waited = 0
        while busy && waited < 60 {
            try? await Task.sleep(for: .milliseconds(50))
            waited += 1
        }
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let state = try await api.perform(action, gameId: gameId)
            if !silent { error = nil }
            await apply(state, myAction: action)
        } catch {
            self.error = (error as? APIError)?.message ?? error.localizedDescription
        }
    }

    func tapHandCard(_ entry: HandEntry) async {
        guard let state = display, state.myTurn else { return }
        if state.pending?.spell != nil || state.pending?.attackerIndex != nil { return }
        if selectedHandCard == entry.card.id {
            guard entry.playable else { return }
            selectedHandCard = nil
            await perform(entry.card.isMonster ? .playCard(entry.card.id) : .selectSpell(entry.card.id))
        } else {
            selectedHandCard = entry.card.id
            if hapticsOn { UISelectionFeedbackGenerator().selectionChanged() }
        }
    }

    func playSelected() async {
        guard let id = selectedHandCard, let entry = display?.me?.hand?.first(where: { $0.card.id == id }) else { return }
        selectedHandCard = nil
        await perform(entry.card.isMonster ? .playCard(id) : .selectSpell(id))
    }

    func tapMyMonster(_ monster: FieldMonster) async {
        guard let state = display, state.myTurn else { return }
        selectedHandCard = nil
        if state.pending?.spellTarget == "me" {
            await perform(.confirmSpellTarget(monster.index))
        } else if state.pending?.attackerIndex == monster.index {
            await perform(.cancelAttack)
        } else if state.pending?.spell == nil, state.pending?.attackerIndex == nil,
                  state.canAttackThisTurn == true, !monster.attacked {
            await perform(.selectAttacker(monster.index))
        }
    }

    func tapOpponentMonster(_ monster: FieldMonster) async {
        guard let state = display, state.myTurn else { return }
        if state.pending?.attackerIndex != nil {
            await perform(.confirmAttackTarget(monster.index))
        } else if state.pending?.spellTarget == "opponent" {
            await perform(.confirmSpellTarget(monster.index))
        }
    }

    func cancelPending() async {
        guard let pending = display?.pending else { return }
        if pending.spell != nil { await perform(.cancelSpell) }
        else if pending.attackerIndex != nil { await perform(.cancelAttack) }
    }

    // MARK: Efeitos

    /// Mostra o novo estado depois de tocar o efeito que levou a ele.
    private func apply(_ new: GameState, myAction: GameAction? = nil) async {
        guard let old = display, old.isInProgress, new.isInProgress || new.isFinished else {
            display = new
            return
        }
        animating = true
        defer { animating = false }

        let event = new.lastEvent
        let eventChanged = event != nil && (event != old.lastEvent || new.version != old.version)
        let castSpell = spellWasCast(old: old, new: new, action: myAction)

        if let castSpell {
            // B07: a carta aparece no centro, depois o círculo mágico cai no alvo.
            withAnimation(.easeOut(duration: 0.25)) { spellCast = castSpell }
            haptic(.medium)
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 650))
            await impact(old: old, new: new, attacker: nil, spell: true)
            withAnimation(.easeOut(duration: 0.25)) { spellCast = nil }
        } else if eventChanged, let event, event.type == "attack" || event.type == "direct" {
            let actor: SlotKey.Side = event.actor == "me" ? .me : .opponent
            let attackerKey = event.index.map { SlotKey(side: actor, index: $0) }
            if let attackerKey, !reduceMotion {
                // Tabela do FigCraft: avança até o alvo com .easeIn 0,18 s e volta com mola.
                withAnimation(.easeIn(duration: 0.18)) { lunge[attackerKey] = actor == .me ? -70 : 70 }
                try? await Task.sleep(for: .milliseconds(180))
            }
            await impact(old: old, new: new, attacker: attackerKey, direct: event.type == "direct")
            if let attackerKey { withAnimation(.spring(duration: 0.3)) { lunge[attackerKey] = nil } }
        } else {
            await impact(old: old, new: new, attacker: nil)
        }

        let turnChanged = old.isMyTurn != new.isMyTurn
        withAnimation(.easeOut(duration: 0.25)) { display = new }

        if eventChanged, let event, event.type == "summon", let index = event.index {
            // B02: coluna de luz e anéis por 0,6 s.
            let key = SlotKey(side: event.actor == "me" ? .me : .opponent, index: index)
            try? await Task.sleep(for: .milliseconds(40))
            withAnimation(.easeOut(duration: 0.12)) { slotFX[key] = .summon }
            haptic(.medium)
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 650))
            withAnimation(.easeOut(duration: 0.2)) { slotFX[key] = nil }
        }
        if turnChanged && new.isInProgress { showBanner(new.myTurn ? "あなたのターン" : "相手のターン") }
        if new.isFinished { notify(new.winner == "me" ? .success : .error) }
    }

    /// Momento do golpe: números, corte, escudo, golpe direto, magia e cartas quebrando.
    private func impact(old: GameState, new: GameState, attacker: SlotKey?, direct: Bool = false, spell: Bool = false) async {
        var newFloats: [FloatNumber] = []
        var fx: [SlotKey: SlotFX] = [:]
        var hitSlots: Set<SlotKey> = []
        var destroyed: Set<SlotKey> = []
        var pfx: [SlotKey.Side: PlayerFX] = [:]

        func player(_ state: GameState, _ side: SlotKey.Side) -> PlayerState? { side == .me ? state.me : state.opponent }
        let attackerMonster = attacker.flatMap { a in player(old, a.side)?.field.first { $0.index == a.index } }

        for side in [SlotKey.Side.me, .opponent] {
            let oldField = player(old, side)?.field ?? []
            let newField = player(new, side)?.field ?? []
            for monster in oldField {
                let key = SlotKey(side: side, index: monster.index)
                guard let now = newField.first(where: { $0.card.id == monster.card.id }) else {
                    destroyed.insert(key)
                    let refund = max(0, (player(new, side)?.cost ?? 0) - (player(old, side)?.cost ?? 0))
                    fx[key] = .destroy(refund: side == attacker?.side ? 0 : refund)
                    if let attackerMonster, attacker?.side != side {
                        let dmg = max(attackerMonster.atk - monster.def, 0)
                        newFloats.append(FloatNumber(anchor: .slot(key), text: "−\(dmg)", kind: .damage,
                                                     detail: "ATK \(attackerMonster.atk) − DEF \(monster.def) = \(dmg)", big: true))
                    }
                    hitSlots.insert(key)
                    continue
                }
                let delta = now.currentHp - monster.currentHp
                if delta < 0 {
                    if spell {
                        newFloats.append(FloatNumber(anchor: .slot(key), text: "−\(-delta)", kind: .spell, big: true))
                        fx[key] = .spell(strike: true)
                    } else {
                        let detail = attackerMonster.map { "ATK \($0.atk) − DEF \(monster.def) = \(-delta)" }
                        newFloats.append(FloatNumber(anchor: .slot(key), text: "−\(-delta)", kind: .damage, detail: detail, big: true))
                        fx[key] = .hit
                    }
                    hitSlots.insert(key)
                } else if delta > 0 {
                    newFloats.append(FloatNumber(anchor: .slot(key), text: "+\(delta)", kind: .heal))
                    if spell { fx[key] = .spell(strike: false) }
                }
                let atkDelta = now.atk - monster.atk
                if atkDelta != 0 {
                    newFloats.append(FloatNumber(anchor: .slot(key), text: "ATK\(atkDelta > 0 ? "+" : "−")\(abs(atkDelta))", kind: atkDelta > 0 ? .buff : .debuff))
                    if spell, fx[key] == nil { fx[key] = .spell(strike: atkDelta < 0) }
                }
            }
        }

        // B05: ataque que não tirou nada, a defesa segurou.
        var guarded = false
        if let attacker, let attackerMonster, !direct, hitSlots.isEmpty, let target = new.lastEvent?.target {
            let side: SlotKey.Side = attacker.side == .me ? .opponent : .me
            let key = SlotKey(side: side, index: target)
            let def = player(old, side)?.field.first { $0.index == target }?.def ?? 0
            fx[key] = .guarded(atk: attackerMonster.atk, def: def, fromBelow: attacker.side == .me)
            guarded = true
        }

        for side in [SlotKey.Side.me, .opponent] {
            let before = player(old, side)?.hp ?? 0
            let after = player(new, side)?.hp ?? 0
            if after < before {
                newFloats.append(FloatNumber(anchor: .player(side), text: "−\(before - after)", kind: spell ? .spell : .damage, big: direct))
                pfx[side] = direct ? .direct : (spell ? .spell : nil)
            }
            if after > before {
                newFloats.append(FloatNumber(anchor: .player(side), text: "+\(after - before)", kind: .heal))
                if spell { pfx[side] = .spell }
            }
        }
        let meHit = (new.me?.hp ?? 0) < (old.me?.hp ?? 0)

        guard !newFloats.isEmpty || !fx.isEmpty || !pfx.isEmpty else { return }

        floats.append(contentsOf: newFloats)
        withAnimation(.easeOut(duration: 0.12)) {
            slotFX.merge(fx) { _, new in new }
            playerFX.merge(pfx) { _, new in new }
            shake.formUnion(spell ? [] : hitSlots)
            if direct, let attacker {
                directHit = attacker.side == .me ? .opponent : .me
                vignette = true
                screenShake = !reduceMotion
            } else if meHit && !spell {
                vignette = true
                screenShake = !reduceMotion
            }
        }
        if direct { notify(.error) }
        else if guarded { haptic(.rigid) }
        else if spell { haptic(.medium) }
        else if !hitSlots.isEmpty || meHit { haptic(.heavy) }

        // Duração da tabela: ataque 0,7 s, defesa 0,6 s, golpe direto 0,8 s.
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : (direct ? 650 : 480)))
        if !destroyed.isEmpty {
            withAnimation(.easeIn(duration: 0.35)) { shatter.formUnion(destroyed) }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 200 : 450))
        }
        withAnimation(.easeOut(duration: 0.25)) {
            for key in fx.keys { slotFX[key] = nil }
            for side in pfx.keys { playerFX[side] = nil }
            shake.removeAll(); shatter.removeAll()
            vignette = false; screenShake = false; directHit = nil
        }
        let ids = Set(newFloats.map(\.id))
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.easeOut(duration: 0.2)) { floats.removeAll { ids.contains($0.id) } }
        }
    }

    /// Detecta a magia que eu acabei de usar (a API não manda last_event para magia).
    private func spellWasCast(old: GameState, new: GameState, action: GameAction?) -> Card? {
        guard let action else { return nil }
        switch action {
        case .confirmSpellTarget, .selectSpell, .playCard: break
        default: return nil
        }
        let oldHand = Set(old.me?.hand?.map(\.card.id) ?? [])
        let newHand = Set(new.me?.hand?.map(\.card.id) ?? [])
        let gone = oldHand.subtracting(newHand)
        return old.me?.hand?.first { gone.contains($0.card.id) && $0.card.isSpell }?.card
    }

    private func showBanner(_ text: String) {
        banner = text
        Task {
            try? await Task.sleep(for: .milliseconds(1200))
            if banner == text { withAnimation(.easeOut(duration: 0.3)) { banner = nil } }
        }
    }

    private func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard hapticsOn else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard hapticsOn else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}

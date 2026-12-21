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
    enum Kind: Equatable { case damage, heal, `guard`, buff, debuff }
    let id = UUID()
    let anchor: Anchor
    let text: String
    let kind: Kind
}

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
    private(set) var slash: Set<SlotKey> = []
    private(set) var shield: Set<SlotKey> = []
    private(set) var shatter: Set<SlotKey> = []
    private(set) var summonFlash: Set<SlotKey> = []
    private(set) var floats: [FloatNumber] = []
    private(set) var vignette = false
    private(set) var screenShake = false
    private(set) var spellCast: Card?
    private(set) var banner: String?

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
            haptic(.light)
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
            spellCast = castSpell
            haptic(.medium)
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 300 : 750))
            await impact(old: old, new: new, attacker: nil)
            spellCast = nil
        } else if eventChanged, let event, event.type == "attack" || event.type == "direct" {
            let actor: SlotKey.Side = event.actor == "me" ? .me : .opponent
            let attackerKey = event.index.map { SlotKey(side: actor, index: $0) }
            if let attackerKey, !reduceMotion {
                withAnimation(.easeIn(duration: 0.22)) { lunge[attackerKey] = actor == .me ? -70 : 70 }
                try? await Task.sleep(for: .milliseconds(220))
            }
            await impact(old: old, new: new, attacker: attackerKey, direct: event.type == "direct")
            if let attackerKey { withAnimation(.spring(duration: 0.3)) { lunge[attackerKey] = nil } }
        } else {
            await impact(old: old, new: new, attacker: nil)
        }

        let turnChanged = old.isMyTurn != new.isMyTurn
        withAnimation(.easeOut(duration: 0.25)) { display = new }

        if eventChanged, let event, event.type == "summon", let index = event.index {
            let key = SlotKey(side: event.actor == "me" ? .me : .opponent, index: index)
            summonFlash.insert(key)
            haptic(.light)
            try? await Task.sleep(for: .milliseconds(600))
            summonFlash.remove(key)
        }
        if turnChanged && new.isInProgress { showBanner(new.myTurn ? "あなたのターン" : "相手のターン") }
        if new.isFinished { haptic(new.winner == "me" ? .heavy : .rigid) }
    }

    /// Momento do golpe: números, corte, escudo, tremida e cartas quebrando.
    private func impact(old: GameState, new: GameState, attacker: SlotKey?, direct: Bool = false) async {
        var newFloats: [FloatNumber] = []
        var hitSlots: Set<SlotKey> = []
        var guardSlots: Set<SlotKey> = []
        var destroyed: Set<SlotKey> = []

        for side in [SlotKey.Side.me, .opponent] {
            let oldField = (side == .me ? old.me : old.opponent)?.field ?? []
            let newField = (side == .me ? new.me : new.opponent)?.field ?? []
            for monster in oldField {
                let key = SlotKey(side: side, index: monster.index)
                guard let now = newField.first(where: { $0.card.id == monster.card.id }) else {
                    destroyed.insert(key)
                    if let attacker, attacker.side != side {
                        let atk = (attacker.side == .me ? old.me : old.opponent)?.field.first { $0.index == attacker.index }?.atk ?? 0
                        newFloats.append(FloatNumber(anchor: .slot(key), text: "-\(max(atk - monster.def, 0))", kind: .damage))
                    }
                    hitSlots.insert(key)
                    continue
                }
                let delta = now.currentHp - monster.currentHp
                if delta < 0 {
                    newFloats.append(FloatNumber(anchor: .slot(key), text: "\(delta)", kind: .damage))
                    hitSlots.insert(key)
                } else if delta > 0 {
                    newFloats.append(FloatNumber(anchor: .slot(key), text: "+\(delta)", kind: .heal))
                }
                let atkDelta = now.atk - monster.atk
                if atkDelta != 0 {
                    newFloats.append(FloatNumber(anchor: .slot(key), text: "ATK\(atkDelta > 0 ? "+" : "")\(atkDelta)", kind: atkDelta > 0 ? .buff : .debuff))
                }
            }
        }

        // Ataque que não tirou nada: defesa segurou (efeito de escudo, B05).
        if let attacker, !direct, hitSlots.isEmpty, let event = new.lastEvent, let target = event.target {
            let key = SlotKey(side: attacker.side == .me ? .opponent : .me, index: target)
            guardSlots.insert(key)
            newFloats.append(FloatNumber(anchor: .slot(key), text: "0", kind: .guard))
        }

        for side in [SlotKey.Side.me, .opponent] {
            let before = (side == .me ? old.me : old.opponent)?.hp ?? 0
            let after = (side == .me ? new.me : new.opponent)?.hp ?? 0
            if after < before { newFloats.append(FloatNumber(anchor: .player(side), text: "-\(before - after)", kind: .damage)) }
            if after > before { newFloats.append(FloatNumber(anchor: .player(side), text: "+\(after - before)", kind: .heal)) }
        }
        let meHit = (new.me?.hp ?? 0) < (old.me?.hp ?? 0)

        guard !newFloats.isEmpty || !destroyed.isEmpty || !guardSlots.isEmpty else { return }

        floats.append(contentsOf: newFloats)
        if !hitSlots.isEmpty || direct || meHit {
            haptic(.heavy)
            withAnimation(.easeOut(duration: 0.08)) {
                slash.formUnion(hitSlots)
                shake.formUnion(hitSlots)
                if direct || meHit { vignette = meHit; screenShake = !reduceMotion }
            }
        }
        if !guardSlots.isEmpty {
            haptic(.rigid)
            withAnimation(.spring(duration: 0.35)) { shield.formUnion(guardSlots) }
        }
        try? await Task.sleep(for: .milliseconds(450))
        if !destroyed.isEmpty {
            withAnimation(.easeIn(duration: 0.4)) { shatter.formUnion(destroyed) }
            try? await Task.sleep(for: .milliseconds(420))
        }
        withAnimation(.easeOut(duration: 0.3)) {
            slash.removeAll(); shake.removeAll(); shield.removeAll(); shatter.removeAll()
            vignette = false; screenShake = false
        }
        let ids = Set(newFloats.map(\.id))
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            floats.removeAll { ids.contains($0.id) }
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
}

import SwiftUI

/// Telas B01 a B11: tabuleiro, ações e efeitos.
struct BattleView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let gameId: Int
    @State private var vm: BattleViewModel?
    @State private var confirmSurrender = false
    @State private var showLog = false

    var body: some View {
        ZStack {
            Theme.pageBackground.ignoresSafeArea()
            if let vm, let state = vm.display, state.me != nil {
                BattleBoard(vm: vm, state: state, showLog: $showLog, confirmSurrender: $confirmSurrender)
                    .offset(x: vm.screenShake ? 6 : 0)
                    .animation(vm.screenShake ? .linear(duration: 0.05).repeatCount(5, autoreverses: true) : .default, value: vm.screenShake)
                EffectsOverlay(vm: vm)
                if state.isFinished {
                    ResultOverlay(won: state.winner == "me", state: state, onRematch: { await rematch(state) }) { next in
                        app.dataChanged()
                        if let next { app.selectedTab = next }
                        dismiss()
                    }
                    .transition(.opacity)
                }
            } else if let error = vm?.error {
                VStack(spacing: 16) {
                    ErrorBanner(message: error)
                    Button("戻る") { dismiss() }.buttonStyle(.arcanaSecondary)
                }
                .padding(24)
            } else {
                LoadingView()
            }
        }
        .preferredColorScheme(.dark)
        .confirmationDialog("降参しますか？", isPresented: $confirmSurrender, titleVisibility: .visible) {
            Button("降参する", role: .destructive) { Task { await vm?.perform(.surrender) } }
        } message: {
            Text("この対戦は敗北になります。")
        }
        .sheet(isPresented: $showLog) {
            BattleLogSheet(lines: vm?.display?.log ?? [])
                .presentationDetents([.medium, .large])
                .presentationBackground(Theme.surface)
        }
        .task(id: gameId) {
            let model = BattleViewModel(gameId: gameId, api: app.api)
            model.reduceMotion = reduceMotion
            vm = model
            await model.start()
        }
    }
}

extension BattleView {
    /// もう一度対戦: contra a CPU, começa outra partida com o mesmo deck e a mesma dificuldade.
    /// Sem essa informação (partida online ou retomada depois de abrir o app), volta para a aba 対戦.
    fileprivate func rematch(_ state: GameState) async {
        app.dataChanged()
        if state.mode == "cpu", let setup = app.lastCPUSetup {
            do {
                let game = try await app.api.startCPUGame(deckId: setup.deckId, difficulty: setup.difficulty)
                vm = nil
                app.activeGameId = game.id
                return
            } catch {
                _ = app.handle(error)
            }
        }
        app.selectedTab = .battle
        dismiss()
    }
}

// MARK: - Tabuleiro

private struct BattleBoard: View {
    let vm: BattleViewModel
    let state: GameState
    @Binding var showLog: Bool
    @Binding var confirmSurrender: Bool

    var body: some View {
        GeometryReader { geo in
            let tall = geo.size.height > 720
            let slotWidth = min(64 * (geo.size.width - 32) / 358, (geo.size.width - 32 - 6 - 4 * 8) / 5)
                VStack(spacing: 0) {
                    topBar
                    Color.clear.frame(height: 18)
                    PlayerPanel(player: state.opponent!, enemy: true)
                        .overlay { PlayerEffects(vm: vm, side: .opponent) }
                        .zIndex(vm.playerFX[.opponent] != nil ? 3 : 0)
                    HStack(spacing: -5) {
                        Spacer()
                        ForEach(0..<min(state.opponent!.handCount, 7), id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 3)
                                .fill(LinearGradient(colors: [Color(hex: 0x4A3A80), Theme.surface2], startPoint: .top, endPoint: .bottom))
                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.gold.opacity(0.53), lineWidth: 1))
                                .frame(width: 14, height: 20)
                        }
                        Color.clear.frame(width: 11, height: 1)
                    }
                    .frame(height: 20)
                    .padding(.top, 8)
                    .accessibilityHidden(true)
                    FieldRow(vm: vm, side: .opponent, monsters: state.opponent!.field, slotWidth: slotWidth,
                             targetable: opponentTargetable, selectedIndex: nil)
                        .zIndex(vm.hasFX(.opponent) ? 5 : (opponentTargetable ? 2 : 0))
                    Spacer(minLength: 10).frame(maxHeight: 39)
                    logLine
                        .overlay { callout.offset(y: vm.directHit != nil ? 17 : 4) }
                        .zIndex(4)
                    Spacer(minLength: 10).frame(maxHeight: 17)
                    FieldRow(vm: vm, side: .me, monsters: state.me!.field, slotWidth: slotWidth,
                             targetable: state.pending?.spellTarget == "me", selectedIndex: state.pending?.attackerIndex,
                             attackReady: canSelectAttacker)
                        .zIndex(vm.hasFX(.me) ? 5 : 0)
                    Color.clear.frame(height: 13)
                    PlayerPanel(player: state.me!, enemy: false)
                        .overlay { PlayerEffects(vm: vm, side: .me) }
                        .zIndex(vm.playerFX[.me] != nil ? 3 : 0)
                    Spacer(minLength: 6)
                    hintBar
                    HandFan(vm: vm, hand: state.me?.hand ?? [], width: geo.size.width, myTurn: state.myTurn,
                            cardWidth: tall ? 110 : 90)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .frame(width: geo.size.width, height: geo.size.height)
                .background(alignment: .top) {
                    // Chão da arena: brilho roxo fraco atrás dos campos (só na batalha).
                    Ellipse()
                        .fill(RadialGradient(colors: [Color(hex: 0x3A2A70, alpha: 0.27), .clear], center: .center, startRadius: 0, endRadius: 300))
                        .frame(width: 600, height: 300)
                        .offset(y: tall ? 180 : 140)
                        .allowsHitTesting(false)
                }
        }
    }

    private var opponentTargetable: Bool {
        state.myTurn && (state.pending?.attackerIndex != nil || state.pending?.spellTarget == "opponent")
    }

    private var canSelectAttacker: Bool {
        state.myTurn && state.canAttackThisTurn == true && state.pending?.spell == nil && state.pending?.attackerIndex == nil
    }

    private var topBar: some View {
        let canEnd = state.myTurn && !vm.busy && !vm.animating
        return HStack(spacing: 6) {
            Text(state.myTurn ? "あなたのターン" : "相手のターン")
                .font(ArcanaFont.sans(13, weight: .semibold))
                .foregroundStyle(state.myTurn ? Theme.onGold : .white)
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(state.myTurn ? Theme.gold : Color(hex: 0xA2453D), in: RoundedRectangle(cornerRadius: 4))
            Text("ターン \(state.turnCount ?? 1)").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                .padding(.leading, 9)
            Spacer()
            Button { confirmSurrender = true } label: {
                Text("降参").font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.attack)
                    .frame(width: 56, height: 30)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.attack.opacity(0.67), lineWidth: 1))
            }
            .buttonStyle(.plain)
            Button {
                vm.selectedHandCard = nil
                Task { await vm.perform(.endTurn) }
            } label: {
                Text("ターン終了").font(ArcanaFont.sans(13, weight: .semibold))
                    .foregroundStyle(canEnd ? Theme.onGold : Theme.dim)
                    .frame(width: 82, height: 30)
                    .background(canEnd ? Theme.gold : Theme.surface2, in: RoundedRectangle(cornerRadius: 5))
            }
            .buttonStyle(.plain)
            .disabled(!canEnd)
        }
    }

    /// B03 (escolher alvo) e B06 (golpe direto): faixa sobre a linha do log.
    @ViewBuilder private var callout: some View {
        if let side = vm.directHit {
            BattleCallout(title: side == .opponent ? "ダイレクトアタック！" : "相手のダイレクトアタック！",
                          subtitle: side == .opponent ? "相手のフィールドにモンスターがいない" : "あなたのフィールドにモンスターがいない",
                          color: Theme.attack)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
        } else if state.myTurn, !vm.animating, let index = state.pending?.attackerIndex,
                  let attacker = state.me?.field.first(where: { $0.index == index }) {
            BattleCallout(title: "攻撃する相手を選んでください",
                          subtitle: "\(attacker.card.name) ATK \(attacker.atk)　キャンセルするにはもう一度タップ",
                          color: Theme.gold)
                .transition(.opacity)
        } else if state.myTurn, !vm.animating, let spell = state.pending?.spell, state.pending?.spellTarget != nil {
            BattleCallout(title: "\(spell.name)の対象を選んでください",
                          subtitle: spell.effectDescription ?? "対象のモンスターをタップ",
                          color: Theme.arcaneLight)
                .transition(.opacity)
        }
    }

    private var logLine: some View {
        Button { showLog = true } label: {
            Text(state.log?.last ?? " ")
                .font(ArcanaFont.sans(12))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Theme.bgDeep.opacity(0.8), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.borderSoft, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("バトルログ: \(state.log?.last ?? "")")
        .accessibilityHint("すべてのログを見る")
    }

    @ViewBuilder private var hintBar: some View {
        let pending = state.pending
        if state.myTurn, pending?.spell != nil {
            hint(text: "", cancel: true)
        } else if state.myTurn, pending?.attackerIndex != nil {
            hint(text: "", cancel: true)
        } else if state.myTurn, let id = vm.selectedHandCard, let entry = state.me?.hand?.first(where: { $0.card.id == id }) {
            Button {
                Task { await vm.playSelected() }
            } label: {
                Text(entry.playable
                     ? (entry.card.isMonster ? "タップで召喚（コスト\(entry.card.cost)）" : "タップで発動（マナ\(entry.card.cost)）")
                     : (entry.card.paysWithMana ? "マナが足りません（必要 \(entry.card.cost)）" : "コストが足りません（必要 \(entry.card.cost)）"))
                    .font(ArcanaFont.sans(13, weight: .semibold))
                    .foregroundStyle(entry.playable ? Theme.onGold : Theme.muted)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(entry.playable ? Theme.gold : Theme.surface2, in: RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .disabled(!entry.playable)
            .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
            .padding(.leading, -6)
        } else if state.myTurn, state.canAttackThisTurn == false {
            hint(text: "先攻の1ターン目は攻撃できません", cancel: false)
        } else if state.isFinished {
            // Partida encerrada: a tela de resultado cobre tudo, então a barra fica vazia.
            Color.clear.frame(maxWidth: .infinity, minHeight: 34)
        } else if !state.myTurn {
            ThinkingBox(cpu: state.mode == "cpu")
                .frame(maxWidth: .infinity)
                .padding(.bottom, -18)
                .zIndex(5)
        } else {
            hint(text: "手札を選ぶか、自分のモンスターで攻撃", cancel: false)
        }
    }

    private func hint(text: String, cancel: Bool) -> some View {
        HStack {
            Text(text).font(ArcanaFont.sans(13, weight: cancel ? .semibold : .regular))
                .foregroundStyle(cancel ? Theme.goldLight : Theme.muted)
            Spacer()
            if cancel {
                Button { Task { await vm.cancelPending() } } label: {
                    Text("キャンセル").font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.gold)
                        .padding(.horizontal, 12).frame(height: 28)
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.gold.opacity(0.67), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 34)
    }
}

private struct PlayerPanel: View {
    let player: PlayerState
    let enemy: Bool

    var body: some View {
        let accent = enemy ? Theme.attack : Theme.gold
        let ratio = player.maxHp > 0 ? max(0, min(1, Double(player.hp) / Double(player.maxHp))) : 0
        let hpColor: Color = ratio <= 0.25 ? Theme.attack : (ratio <= 0.5 ? Theme.gold : Theme.heal)
        return HStack(alignment: .top, spacing: 12) {
            Text(player.avatarLabel)
                .font(ArcanaFont.serif(20)).foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(LinearGradient(colors: [accent, Theme.borderSoft], startPoint: .top, endPoint: .bottom), in: Circle())
                .overlay(Circle().strokeBorder(accent, lineWidth: 2))
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(player.name).font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                    Spacer()
                    Text(verbatim: "\(player.hp) / \(player.maxHp)")
                        .font(ArcanaFont.number(13, weight: .bold))
                        .foregroundStyle(hpColor)
                        .contentTransition(.numericText())
                }
                .frame(height: 21)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.bgDeep).overlay(Capsule().strokeBorder(Theme.borderSoft, lineWidth: 1))
                        Capsule().fill(LinearGradient(colors: [hpColor, hpColor.opacity(0.67)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: geo.size.width * ratio)
                    }
                }
                .frame(height: 10)
                .padding(.top, 1)
                .animation(.easeOut(duration: 0.4), value: player.hp)
                HStack(spacing: 6) {
                    CostPips(cost: player.cost, max: player.maxCost)
                    Spacer()
                    Text("コスト \(player.cost)　山札 \(player.deckCount)　手札 \(player.handCount)")
                        .font(ArcanaFont.sans(11)).foregroundStyle(Theme.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .padding(.top, 7)
                if let mana = player.mana {
                    let maxMana = player.maxMana ?? 10
                    HStack(spacing: 6) {
                        ManaPips(mana: mana, max: maxMana)
                        Spacer()
                        Text("マナ \(mana) / \(maxMana)")
                            .font(ArcanaFont.sans(11)).foregroundStyle(Theme.arcaneLight)
                            .contentTransition(.numericText())
                    }
                    .padding(.top, 4)
                    .animation(.easeOut(duration: 0.3), value: mana)
                }
            }
        }
        .frame(height: player.mana == nil ? 54 : 70, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(player.name)、HP \(player.hp)、コスト \(player.cost)\(player.mana.map { "、マナ \($0)" } ?? "")、山札 \(player.deckCount)、手札 \(player.handCount)")
    }
}

/// Custo em pequenas placas (no lugar das estrelas ✦ genéricas).
private struct CostPips: View {
    let cost: Int
    let max: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                GemStar()
                    .fill(i < cost ? Theme.defense : Theme.borderSoft)
                    .frame(width: 12, height: 12)
            }
        }
    }
}

/// Mana em losangos roxos (igual à Web): usada para ativar magias.
private struct ManaPips: View {
    let mana: Int
    let max: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                Diamond()
                    .fill(i < mana ? Theme.arcane : Theme.borderSoft)
                    .frame(width: 12, height: 12)
            }
        }
    }
}

nonisolated struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.9, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.1, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

private struct FieldRow: View {
    let vm: BattleViewModel
    let side: SlotKey.Side
    let monsters: [FieldMonster]
    let slotWidth: CGFloat
    var targetable: Bool
    var selectedIndex: Int?
    var attackReady = false
    private var zone: Color { side == .me ? Theme.gold : Theme.attack }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                if let monster = monsters.first(where: { $0.index == i }) {
                    let key = SlotKey(side: side, index: i)
                    FieldCardView(monster: monster, width: slotWidth, targetable: targetable,
                                  selected: selectedIndex == i)
                        .overlay { if targetable { TargetRing(width: slotWidth) } }
                        .overlay { SlotEffects(vm: vm, key: key, width: slotWidth) }
                        .overlay {
                            if attackReady && !monster.attacked && side == .me {
                                RoundedRectangle(cornerRadius: Theme.radiusCard).strokeBorder(Theme.goldLight.opacity(0.7), lineWidth: 1)
                            }
                        }
                        .offset(y: vm.lunge[key] ?? 0)
                        .modifier(ShakeEffect(active: vm.shake.contains(key)))
                        .scaleEffect(vm.shatter.contains(key) ? 1.25 : (vm.slotFX[key] == .summon ? 1.08 : 1))
                        .opacity(vm.shatter.contains(key) ? 0 : 1)
                        .blur(radius: vm.shatter.contains(key) ? 3 : 0)
                        .brightness(vm.shatter.contains(key) ? 0.4 : (vm.slotFX[key] == .summon ? 0.15 : 0))
                        .zIndex(vm.lunge[key] != nil || vm.slotFX[key] != nil ? 2 : 0)
                        .onTapGesture {
                            Task {
                                if side == .me { await vm.tapMyMonster(monster) } else { await vm.tapOpponentMonster(monster) }
                            }
                        }
                        .accessibilityAddTraits(.isButton)
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Theme.border.opacity(0.53), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        .frame(width: slotWidth, height: slotWidth * 90 / 64)
                }
            }
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(zone.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(zone.opacity(0.2), lineWidth: 1))
    }
}

/// Mão em leque (cartas sobrepostas e levemente giradas, como na B01).
private struct HandFan: View {
    let vm: BattleViewModel
    let hand: [HandEntry]
    let width: CGFloat
    let myTurn: Bool
    var cardWidth: CGFloat = 92

    var body: some View {
        let count = max(hand.count, 1)
        // Espaço entre cartas: usa toda a largura disponível (até 78% da carta).
        let step = min(cardWidth * 0.78, (width - 32 - cardWidth) / CGFloat(max(count - 1, 1)))
        let center = CGFloat(count - 1) / 2
        let fanHeight = cardWidth * 156 / 110 + 24
        ZStack {
            ForEach(Array(hand.enumerated()), id: \.element.id) { i, entry in
                let offset = CGFloat(i) - center
                let selected = vm.selectedHandCard == entry.card.id
                CardView(card: entry.card, width: cardWidth, highlighted: selected, dimmed: myTurn && !entry.playable && !selected)
                    .shadow(color: selected ? Theme.gold.opacity(0.45) : .black.opacity(0.5), radius: selected ? 14 : 4, y: 2)
                    .rotationEffect(.degrees(Double(offset) * (count > 5 ? 3 : 4)))
                    .offset(x: offset * step, y: (selected ? -22 : 0) + offset * offset * 2.5)
                    .zIndex(selected ? 10 : Double(i))
                    .allowsHitTesting(false)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(entry.playable ? "2回タップで使う" : (entry.card.paysWithMana ? "マナが足りません" : "コストが足りません"))
                    .accessibilityAction { Task { await vm.tapHandCard(entry) } }
            }
            // Faixas de toque: cada carta recebe a fatia que aparece dela no leque,
            // assim o toque nunca pega a carta vizinha (nem a carta levantada).
            ForEach(Array(hand.enumerated()), id: \.element.id) { i, entry in
                let offset = CGFloat(i) - center
                // A parte visível de cada carta vai da sua borda esquerda até a borda
                // esquerda da próxima; a última carta aparece inteira.
                let edge = max(0, (cardWidth - step) / 2)
                let extra: CGFloat = i == count - 1 ? edge * 2 : 0
                // A carta levantada fica por cima das vizinhas: o toque vale a carta inteira.
                let selected = vm.selectedHandCard == entry.card.id
                Color.clear
                    .frame(width: selected ? cardWidth : step + extra, height: fanHeight)
                    .contentShape(Rectangle())
                    .offset(x: selected ? offset * step : offset * step - edge + extra / 2)
                    .onTapGesture { Task { await vm.tapHandCard(entry) } }
                    .accessibilityHidden(true)
                    .zIndex(selected ? 30 : 20)
            }
        }
        .frame(height: cardWidth * 156 / 110 + 24)
        .frame(maxWidth: .infinity)
        .animation(.spring(duration: 0.3), value: vm.selectedHandCard)
        .animation(.spring(duration: 0.35), value: hand.map(\.id))
    }
}

private struct BattleLogSheet: View {
    let lines: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("バトルログ").font(ArcanaFont.serif(20)).foregroundStyle(Theme.text)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(lines.enumerated().reversed()), id: \.offset) { _, line in
                        Text(line).font(ArcanaFont.sans(13)).foregroundStyle(Theme.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Rectangle().fill(Theme.borderSoft).frame(height: 1)
                    }
                }
            }
        }
        .padding(20)
    }
}

// MARK: - Resultado (B10 勝利 / B11 敗北)

/// B10 勝利 / B11 敗北.
private struct ResultOverlay: View {
    let won: Bool
    let state: GameState
    /// もう一度対戦.
    var onRematch: () async -> Void
    /// Aba para abrir ao fechar (nil = voltar para onde estava).
    var onClose: (MainTab?) -> Void
    @State private var appear = false
    @State private var starting = false
    @State private var turn = false

    var body: some View {
        ZStack {
            Color(hex: 0x08070D).opacity(won ? 0.87 : 0.9).ignoresSafeArea()
            if won {
                BurstStar(points: 18, inner: 0.15)
                    .fill(RadialGradient(colors: [Theme.goldLight.opacity(0.33), Theme.gold.opacity(0)], center: .center, startRadius: 0, endRadius: 310))
                    .frame(width: 620, height: 620)
                    .rotationEffect(.degrees(turn ? 20 : 0))
                    .offset(y: -86)
                    .allowsHitTesting(false)
            } else {
                CrackLine()
                    .stroke(Theme.dim.opacity(0.53), lineWidth: 1.5)
                    .frame(height: 32)
                    .offset(y: -55)
                    .allowsHitTesting(false)
            }
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Text(won ? "VICTORY" : "DEFEAT")
                    .font(ArcanaFont.sans(16, weight: .semibold)).tracking(10)
                    .foregroundStyle(won ? Theme.gold : Theme.dim)
                Text(won ? "勝利" : "敗北")
                    .font(ArcanaFont.serif(88))
                    .foregroundStyle(won ? Theme.goldLight : Color(hex: 0xB8A9C9))
                    .shadow(color: won ? Theme.gold.opacity(0.5) : .clear, radius: 20)
                    .frame(height: 132)
                    .scaleEffect(appear ? 1 : 0.85)
                if won {
                    VStack(spacing: 12) {
                        row("対戦相手", state.opponent?.name ?? "", Theme.text)
                        row("ターン数", "\(state.turnCount ?? 0)", Theme.text)
                        row("残りHP", "\(state.me?.hp ?? 0) / \(state.me?.maxHp ?? 0)", Theme.heal)
                    }
                    .padding(18)
                    .frame(width: 300)
                    .background(Theme.surface.opacity(0.93), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.gold.opacity(0.4), lineWidth: 1))
                    .padding(.top, 18)
                } else {
                    Text("デッキを見直して、もう一度挑戦しよう")
                        .font(ArcanaFont.sans(14)).foregroundStyle(Theme.muted)
                        .padding(.top, 18)
                }
                Spacer(minLength: 0).frame(maxHeight: won ? 55 : 159)
                VStack(spacing: 12) {
                    Button {
                        starting = true
                        Task {
                            await onRematch()
                            starting = false
                        }
                    } label: {
                        if starting { ProgressView().tint(Theme.onGold) } else { Text("もう一度対戦") }
                    }
                    .buttonStyle(.arcanaPrimary)
                    .disabled(starting)
                    if won {
                        Button("ホームへ戻る") { onClose(.home) }.buttonStyle(.arcanaSecondary)
                    } else {
                        Button("デッキを編集") { onClose(.decks) }.buttonStyle(.arcanaSecondary)
                    }
                }
                .frame(width: 300)
                Spacer(minLength: 0)
            }
            .opacity(appear ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.6).delay(0.2)) { appear = true }
            withAnimation(.linear(duration: 30).repeatForever(autoreverses: false)) { turn = true }
        }
        .accessibilityElement(children: .contain)
    }

    private func row(_ label: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(label).font(ArcanaFont.sans(14)).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(color)
        }
    }
}

/// Rachadura que corta a tela no B11.
nonisolated struct CrackLine: Shape {
    func path(in rect: CGRect) -> Path {
        let ys: [CGFloat] = [0.5, 0.2, 0.7, 0.35, 0.9, 0.4, 0.75, 0.15, 0.6, 0.45]
        var p = Path()
        for (i, y) in ys.enumerated() {
            let pt = CGPoint(x: rect.minX + CGFloat(i) / CGFloat(ys.count - 1) * rect.width, y: rect.minY + y * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}

/// Estrela de 4 pontas das gemas de custo (igual ao FigCraft: 4 pontas, raio interno 45%).
nonisolated struct GemStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        for i in 0..<8 {
            let a = -Double.pi / 2 + Double(i) * Double.pi / 4
            let rr = i.isMultiple(of: 2) ? r : r * 0.45
            let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

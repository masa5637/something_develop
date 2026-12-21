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
                    ResultOverlay(won: state.winner == "me", turns: state.turnCount ?? 0) {
                        app.dataChanged()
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
        .task {
            let model = BattleViewModel(gameId: gameId, api: app.api)
            model.reduceMotion = reduceMotion
            vm = model
            await model.start()
        }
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
            let slotWidth = min(geo.size.height > 760 ? 74 : 62, (geo.size.width - 32 - 4 * 8 - 16) / 5)
            VStack(spacing: geo.size.height > 760 ? 14 : 8) {
                topBar
                PlayerPanel(player: state.opponent!, enemy: true)
                FieldRow(vm: vm, side: .opponent, monsters: state.opponent!.field, slotWidth: slotWidth,
                         targetable: opponentTargetable, selectedIndex: nil)
                logLine
                FieldRow(vm: vm, side: .me, monsters: state.me!.field, slotWidth: slotWidth,
                         targetable: state.pending?.spellTarget == "me", selectedIndex: state.pending?.attackerIndex,
                         attackReady: canSelectAttacker)
                PlayerPanel(player: state.me!, enemy: false)
                Spacer(minLength: 0)
                hintBar
                HandFan(vm: vm, hand: state.me?.hand ?? [], width: geo.size.width, myTurn: state.myTurn, cardWidth: geo.size.height > 760 ? 112 : 86)
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
        }
    }

    private var opponentTargetable: Bool {
        state.myTurn && (state.pending?.attackerIndex != nil || state.pending?.spellTarget == "opponent")
    }

    private var canSelectAttacker: Bool {
        state.myTurn && state.canAttackThisTurn == true && state.pending?.spell == nil && state.pending?.attackerIndex == nil
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Text(state.myTurn ? "あなたのターン" : "相手のターン")
                .font(ArcanaFont.sans(13, weight: .bold))
                .foregroundStyle(state.myTurn ? Theme.onGold : .white)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(state.myTurn ? Theme.gold : Color(hex: 0xA2453D), in: RoundedRectangle(cornerRadius: Theme.radiusButton))
            Text("ターン \(state.turnCount ?? 1)").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
            Spacer()
            Button("降参") { confirmSurrender = true }
                .buttonStyle(.arcana(.danger, height: 32, fullWidth: false))
            Button("ターン終了") {
                vm.selectedHandCard = nil
                Task { await vm.perform(.endTurn) }
            }
            .buttonStyle(.arcana(.primary, height: 32, fullWidth: false))
            .disabled(!state.myTurn || vm.busy || vm.animating)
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
                .frame(height: 30)
                .background(Theme.bg.opacity(0.7), in: RoundedRectangle(cornerRadius: Theme.radiusButton))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusButton).strokeBorder(Theme.borderSoft, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("バトルログ: \(state.log?.last ?? "")")
        .accessibilityHint("すべてのログを見る")
    }

    @ViewBuilder private var hintBar: some View {
        let pending = state.pending
        if state.myTurn, let spell = pending?.spell {
            hint(text: "\(spell.name)の対象を選んでください", cancel: true)
        } else if state.myTurn, pending?.attackerIndex != nil {
            hint(text: "攻撃する相手を選んでください", cancel: true)
        } else if state.myTurn, let id = vm.selectedHandCard, let entry = state.me?.hand?.first(where: { $0.card.id == id }) {
            Button {
                Task { await vm.playSelected() }
            } label: {
                Text(entry.playable
                     ? (entry.card.isMonster ? "タップで召喚（コスト\(entry.card.cost)）" : "タップで発動（コスト\(entry.card.cost)）")
                     : "コストが足りません（必要 \(entry.card.cost)）")
            }
            .buttonStyle(.arcana(entry.playable ? .primary : .ghost, height: 34, fullWidth: false))
            .disabled(!entry.playable)
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if state.myTurn, state.canAttackThisTurn == false {
            hint(text: "先攻の1ターン目は攻撃できません", cancel: false)
        } else if !state.myTurn {
            hint(text: "相手が行動中…", cancel: false)
        } else {
            hint(text: "手札を選ぶか、自分のモンスターで攻撃", cancel: false)
        }
    }

    private func hint(text: String, cancel: Bool) -> some View {
        HStack {
            Text(text).font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
            Spacer()
            if cancel {
                Button("キャンセル") { Task { await vm.cancelPending() } }
                    .buttonStyle(.arcana(.secondary, height: 30, fullWidth: false))
            }
        }
        .frame(height: 34)
    }
}

private struct PlayerPanel: View {
    let player: PlayerState
    let enemy: Bool

    var body: some View {
        HStack(spacing: 12) {
            Avatar(label: player.avatarLabel, enemy: enemy, size: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(player.name).font(ArcanaFont.serif(15)).foregroundStyle(Theme.text).lineLimit(1)
                    Spacer()
                    Text(verbatim: "\(player.hp) / \(player.maxHp)")
                        .font(ArcanaFont.number(14, weight: .bold))
                        .foregroundStyle(Theme.heal)
                        .contentTransition(.numericText())
                }
                HPBar(value: player.hp, max: player.maxHp, height: 7)
                HStack(spacing: 6) {
                    CostPips(cost: player.cost, max: player.maxCost)
                    Spacer()
                    Text("コスト \(player.cost)　山札 \(player.deckCount)　手札 \(player.handCount)")
                        .font(ArcanaFont.sans(10)).foregroundStyle(Theme.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(player.name)、HP \(player.hp)、コスト \(player.cost)、山札 \(player.deckCount)、手札 \(player.handCount)")
    }
}

/// Custo em pequenas placas (no lugar das estrelas ✦ genéricas).
private struct CostPips: View {
    let cost: Int
    let max: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                Rectangle()
                    .fill(i < cost ? Theme.defense : Theme.borderSoft)
                    .frame(width: 7, height: 10)
                    .rotationEffect(.degrees(45))
                    .scaleEffect(0.75)
            }
        }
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

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                if let monster = monsters.first(where: { $0.index == i }) {
                    let key = SlotKey(side: side, index: i)
                    FieldCardView(monster: monster, width: slotWidth, targetable: targetable,
                                  selected: selectedIndex == i)
                        .overlay { SlotEffects(vm: vm, key: key) }
                        .overlay {
                            if attackReady && !monster.attacked && side == .me {
                                RoundedRectangle(cornerRadius: Theme.radiusCard).strokeBorder(Theme.goldLight.opacity(0.7), lineWidth: 1)
                            }
                        }
                        .offset(y: vm.lunge[key] ?? 0)
                        .modifier(ShakeEffect(active: vm.shake.contains(key)))
                        .scaleEffect(vm.shatter.contains(key) ? 1.25 : (vm.summonFlash.contains(key) ? 1.08 : 1))
                        .opacity(vm.shatter.contains(key) ? 0 : 1)
                        .blur(radius: vm.shatter.contains(key) ? 3 : 0)
                        .brightness(vm.summonFlash.contains(key) || vm.shatter.contains(key) ? 0.5 : 0)
                        .zIndex(vm.lunge[key] != nil ? 2 : 0)
                        .onTapGesture {
                            Task {
                                if side == .me { await vm.tapMyMonster(monster) } else { await vm.tapOpponentMonster(monster) }
                            }
                        }
                        .accessibilityAddTraits(.isButton)
                } else {
                    EmptySlot(width: slotWidth)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0x15121F), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.borderSoft, lineWidth: 1))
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
        let step = min(cardWidth + 6, (width - 56 - cardWidth) / CGFloat(max(count - 1, 1)))
        ZStack {
            ForEach(Array(hand.enumerated()), id: \.element.id) { i, entry in
                let center = CGFloat(count - 1) / 2
                let offset = CGFloat(i) - center
                let selected = vm.selectedHandCard == entry.card.id
                CardView(card: entry.card, width: cardWidth, highlighted: selected, dimmed: myTurn && !entry.playable && !selected)
                    .shadow(color: selected ? Theme.gold.opacity(0.35) : .black.opacity(0.5), radius: selected ? 10 : 4, y: 2)
                    .rotationEffect(.degrees(selected ? 0 : Double(offset) * 4), anchor: .bottom)
                    .offset(x: offset * step, y: selected ? -26 : abs(offset) * 6)
                    .zIndex(selected ? 10 : Double(i))
                    .onTapGesture { Task { await vm.tapHandCard(entry) } }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(entry.playable ? "2回タップで使う" : "コストが足りません")
            }
        }
        .frame(height: cardWidth * 156 / 110 + 20)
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

private struct ResultOverlay: View {
    let won: Bool
    let turns: Int
    var onClose: () -> Void
    @State private var appear = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 18) {
                ZStack {
                    Text(won ? "勝" : "敗")
                        .font(ArcanaFont.serif(200))
                        .foregroundStyle((won ? Theme.gold : Theme.attack).opacity(0.12))
                    VStack(spacing: 8) {
                        Text(won ? "VICTORY" : "DEFEAT")
                            .font(ArcanaFont.serif(14)).tracking(6)
                            .foregroundStyle(won ? Theme.gold : Theme.attack)
                        Text(won ? "勝利" : "敗北")
                            .font(ArcanaFont.serif(56)).tracking(8)
                            .foregroundStyle(won ? Theme.goldLight : Theme.text)
                        Text("\(turns)ターンの戦い").font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                    }
                }
                .scaleEffect(appear ? 1 : 0.85)
                .opacity(appear ? 1 : 0)
                Button("ホームに戻る", action: onClose).buttonStyle(.arcanaPrimary).padding(.horizontal, 40)
            }
            .padding(24)
        }
        .onAppear { withAnimation(.spring(duration: 0.6).delay(0.2)) { appear = true } }
        .accessibilityElement(children: .contain)
    }
}

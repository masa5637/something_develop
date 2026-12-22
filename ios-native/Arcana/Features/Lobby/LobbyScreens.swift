import SwiftUI

enum LobbyRoute: Hashable { case cpu, online }

/// Tela 06: 対戦モード.
struct BattleModeView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(title: "対戦", subtitle: "対戦モードを選択")
                NavigationLink(value: LobbyRoute.cpu) {
                    modeRow(rune: "機", title: "CPU対戦", detail: "難易度を選んでCPUと戦う", accent: Theme.defense)
                }
                NavigationLink(value: LobbyRoute.online) {
                    modeRow(rune: "対", title: "オンライン対戦", detail: "ランダムマッチ・ルームコードで対戦", accent: Theme.arcane)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("デッキのルール").font(ArcanaFont.serif(14)).tracking(1).foregroundStyle(Theme.gold)
                    Text("\(app.rules.deck.maxCards)枚以内・モンスター\(app.rules.deck.minMonster)枚以上・魔法\(app.rules.deck.minSpell)枚以上・300族は\(app.rules.deck.maxTier300)枚まで")
                        .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                }
                .panel(fill: Color(hex: 0x141226))
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
        }
        .buttonStyle(.plain)
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: LobbyRoute.self) { route in
            switch route {
            case .cpu: CPUSetupView()
            case .online: OnlineLobbyView()
            }
        }
    }

    private func modeRow(rune: String, title: String, detail: String, accent: Color) -> some View {
        HStack(spacing: 16) {
            Text(rune)
                .font(ArcanaFont.serif(30))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(LinearGradient(colors: [accent, Theme.borderSoft], startPoint: .top, endPoint: .bottom),
                            in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(ArcanaFont.sans(19, weight: .semibold)).foregroundStyle(Theme.text)
                Text(detail).font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("›").font(ArcanaFont.sans(28)).foregroundStyle(Theme.gold)
        }
        .padding(20)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(accent.opacity(0.4), lineWidth: 1.5))
    }
}

/// Lista de decks para escolher (rádio).
struct DeckPicker: View {
    let decks: [Deck]
    @Binding var selection: Int?
    let rules: Rules

    var body: some View {
        VStack(spacing: 14) {
            ForEach(decks) { deck in
                let on = selection == deck.id
                Button { selection = deck.id } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().strokeBorder(on ? Theme.gold : Theme.dim, lineWidth: 2)
                            if on { Circle().fill(Theme.gold).frame(width: 10, height: 10) }
                        }
                        .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(deck.name).font(ArcanaFont.sans(16, weight: .semibold))
                                .foregroundStyle(deck.validForBattle ? Theme.text : Theme.dim)
                            Text("\(deck.totalCount) / \(rules.deck.maxCards)枚").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Badge(deck.validForBattle ? "バトル可" : "条件未達", kind: deck.validForBattle ? .ok : .ng)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(on ? Theme.surface2 : Theme.surface, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(on ? Theme.gold : Theme.borderSoft, lineWidth: on ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Tela 07: CPU対戦の準備.
struct CPUSetupView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var decks: [Deck] = []
    @State private var deckId: Int?
    @State private var difficulty = "mid"
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: "CPU対戦", backLabel: "対戦", onBack: { dismiss() })
                SectionLabel("難易度")
                ArcanaSegmented(options: app.rules.difficulties.map { ($0.key, $0.label) }, selection: $difficulty)
                SectionLabel("使用するデッキ")
                DeckPicker(decks: decks, selection: $deckId, rules: app.rules)
                if let error { ErrorBanner(message: error) }
                Color.clear.frame(height: 20)
                Button {
                    Task { await start() }
                } label: {
                    if busy { ProgressView().tint(Theme.onGold) } else { Text("対戦開始") }
                }
                .buttonStyle(.arcanaPrimary)
                .disabled(deckId == nil || busy)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task {
            decks = (try? await app.api.decks()) ?? []
            deckId = deckId ?? decks.first(where: \.validForBattle)?.id ?? decks.first?.id
        }
    }

    private func start() async {
        guard let deckId else { return }
        busy = true
        defer { busy = false }
        do {
            let game = try await app.api.startCPUGame(deckId: deckId, difficulty: difficulty)
            app.lastCPUSetup = .init(deckId: deckId, difficulty: difficulty)
            app.activeGameId = game.id
            dismiss()
        } catch {
            self.error = app.handle(error)
        }
    }
}

/// Telas 08, 09 e 10: オンライン対戦（ランダムマッチ / 部屋を作る / 待機中 / 部屋に入る）.
/// Modos: 2 = ランダムマッチ (POST games/rooms/random), 0 = 部屋を作る, 1 = 部屋に入る.
struct OnlineLobbyView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode = 2
    @State private var decks: [Deck] = []
    @State private var deckId: Int?
    @State private var code = ""
    @State private var waiting: GameState?
    @State private var error: String?
    @State private var busy = false
    @FocusState private var codeFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(title: "オンライン対戦", backLabel: waiting == nil ? "対戦" : "キャンセル", onBack: { Task { await back() } })
                if let waiting {
                    WaitingRoomView(game: waiting) { Task { await closeRoom() } }
                } else {
                    ArcanaSegmented(options: [(2, "ランダム"), (0, "部屋を作る"), (1, "部屋に入る")], selection: $mode)
                    if mode == 1 { codeInput }
                    SectionLabel("使用するデッキ")
                    DeckPicker(decks: decks, selection: $deckId, rules: app.rules)
                    if mode == 0 {
                        Text("作成するとルームコードが表示されます。相手にコードを伝えてください。")
                            .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                    } else if mode == 2 {
                        Text("WebとiOSのプレイヤーから対戦相手を自動で探します。")
                            .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                    }
                    if let error { ErrorBanner(message: error) }
                    Color.clear.frame(height: mode == 1 ? 10 : 40)
                    Button {
                        Task { await submit() }
                    } label: {
                        if busy { ProgressView().tint(Theme.onGold) } else { Text(submitLabel) }
                    }
                    .buttonStyle(.arcanaPrimary)
                    .disabled(deckId == nil || busy || (mode == 1 && code.count != 4))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task {
            decks = (try? await app.api.decks()) ?? []
            deckId = deckId ?? decks.first(where: \.validForBattle)?.id
        }
        .task(id: waiting?.id) { await pollWaiting() }
        .onChange(of: scenePhase) { _, phase in
            // O servidor deixa de oferecer a sala se o poll parar por 20 s (app em segundo plano).
            // Ao voltar, pedimos a partida aleatória de novo: o servidor devolve a mesma sala.
            if phase == .active, waiting?.isMatchmaking == true { Task { await resumeMatchmaking() } }
        }
    }

    private var submitLabel: String {
        switch mode {
        case 0: "部屋を作る"
        case 1: "部屋に入る"
        default: "対戦相手を探す"
        }
    }

    private var codeInput: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("ルームコード")
            ZStack {
                TextField("", text: $code)
                    .focused($codeFocused)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .keyboardType(.asciiCapable)
                    .opacity(0.01)
                    .onChange(of: code) { _, value in
                        code = String(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(4))
                    }
                HStack(spacing: 10) {
                    ForEach(0..<4, id: \.self) { i in
                        let chars = Array(code)
                        Text(i < chars.count ? String(chars[i]) : "")
                            .font(ArcanaFont.number(34, weight: .semibold))
                            .foregroundStyle(Theme.goldLight)
                            .frame(width: 64, height: 76)
                            .background(Theme.surface2, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5)
                                .strokeBorder(i == chars.count && codeFocused ? Theme.gold : Theme.border, lineWidth: i == chars.count && codeFocused ? 2 : 1))
                    }
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { codeFocused = true }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("ルームコード \(code)")
        }
    }

    private func submit() async {
        guard let deckId else { return }
        busy = true
        defer { busy = false }
        error = nil
        do {
            if mode == 2 {
                let game = try await app.api.randomMatch(deckId: deckId)
                if game.isInProgress { enterBattle(game.id) } else { waiting = game }
            } else if mode == 0 {
                waiting = try await app.api.createRoom(deckId: deckId)
            } else {
                let game = try await app.api.joinRoom(code: code, deckId: deckId)
                app.activeGameId = game.id
                dismiss()
            }
        } catch {
            self.error = app.handle(error)
        }
    }

    /// Espera o adversário entrar (poll a cada 2 s, como no web).
    private func pollWaiting() async {
        guard let room = waiting else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2))
            guard let poll = try? await app.api.poll(id: room.id) else { continue }
            if poll.status == "in_progress" {
                enterBattle(room.id)
                return
            }
        }
    }

    private func enterBattle(_ id: Int) {
        waiting = nil
        app.activeGameId = id
        dismiss()
    }

    private func resumeMatchmaking() async {
        guard let deckId, let room = waiting, room.isMatchmaking else { return }
        guard let game = try? await app.api.randomMatch(deckId: deckId) else { return }
        if game.isInProgress { enterBattle(game.id) } else if game.id != room.id { waiting = game }
    }

    private func closeRoom() async {
        guard let room = waiting else { return }
        try? await app.api.closeRoom(id: room.id)
        waiting = nil
    }

    private func back() async {
        if waiting != nil { await closeRoom() } else { dismiss() }
    }
}

/// Tela 09: 対戦相手を待機中.
struct WaitingRoomView: View {
    let game: GameState
    var onClose: () -> Void
    @State private var spin = false
    @State private var copied = false

    var body: some View {
        VStack(spacing: 18) {
            if game.isMatchmaking { searching } else { roomPanel }
        }
    }

    /// Partida aleatória: não há código, só a busca.
    private var searching: some View {
        VStack(spacing: 18) {
            VStack(spacing: 18) {
                spinner.frame(width: 96, height: 96)
                Text("対戦相手を探しています…").font(ArcanaFont.serif(18)).tracking(1).foregroundStyle(Theme.text)
                Text("見つかると自動で対戦が始まります").font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.borderSoft, lineWidth: 1))
            .overlay(CornerMarks(length: 12, inset: 5).stroke(Theme.gold.opacity(0.6), lineWidth: 1.2))
            Color.clear.frame(height: 12)
            Button("探すのをやめる", action: onClose).buttonStyle(.arcanaSecondary)
        }
    }

    private var spinner: some View {
        ZStack {
            Circle().stroke(Theme.surface2, lineWidth: 5)
            Circle()
                .trim(from: 0, to: 0.25)
                .stroke(Theme.gold, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: 1.2).repeatForever(autoreverses: false), value: spin)
        }
        .onAppear { spin = true }
        .accessibilityHidden(true)
    }

    private var roomPanel: some View {
        VStack(spacing: 18) {
            VStack(spacing: 16) {
                SectionLabel("ルームコード")
                HStack(spacing: 10) {
                    ForEach(Array((game.roomCode ?? "----").enumerated()), id: \.offset) { _, ch in
                        Text(String(ch))
                            .font(ArcanaFont.number(34, weight: .semibold))
                            .foregroundStyle(Theme.goldLight)
                            .frame(width: 64, height: 76)
                            .background(Theme.surface2, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.border, lineWidth: 1))
                    }
                }
                Text("相手にこのコードを伝えてください").font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.borderSoft, lineWidth: 1))
            .overlay(CornerMarks(length: 12, inset: 5).stroke(Theme.gold.opacity(0.6), lineWidth: 1.2))

            VStack(spacing: 16) {
                spinner.frame(width: 72, height: 72)
                Text("対戦相手を待っています…").font(ArcanaFont.sans(15)).foregroundStyle(Theme.text)
            }
            .padding(.vertical, 20)

            ShareLink(item: "ARCANA で対戦しよう！ ルームコード: \(game.roomCode ?? "")") {
                Text("コードを共有")
            }
            .buttonStyle(.arcanaPrimary)
            Button("部屋を閉じる", action: onClose).buttonStyle(.arcanaSecondary)
        }
    }
}

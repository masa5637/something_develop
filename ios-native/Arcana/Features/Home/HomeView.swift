import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @State private var current: GameState?
    @State private var recent: [GameSummary] = []
    @State private var cardCount = 0
    @State private var deckCount = 0
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ようこそ、召喚師").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                        Text(app.user?.displayName ?? "").font(ArcanaFont.serif(26)).foregroundStyle(Theme.text)
                    }
                    Spacer()
                    Button { app.selectedTab = .settings } label: {
                        Avatar(label: String(app.user?.displayName.prefix(1) ?? "ア"), size: 38)
                    }
                    .accessibilityLabel("設定")
                }
                .padding(.top, 12)

                if let error { ErrorBanner(message: error) }

                if let current, current.isInProgress || current.isWaiting {
                    resumeBanner(current)
                }

                battleHero

                HStack(spacing: 10) {
                    stat(title: "マイカード", value: "\(cardCount)", unit: "枚") { app.selectedTab = .cards }
                        .frame(maxWidth: .infinity)
                    stat(title: "マイデッキ", value: "\(deckCount)", unit: "個") { app.selectedTab = .decks }
                        .frame(width: 128)
                }

                SectionLabel("最近の対戦").padding(.top, 8)
                if recent.isEmpty {
                    Text("まだ対戦の記録がありません").font(ArcanaFont.sans(13)).foregroundStyle(Theme.dim).panel()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(recent.prefix(5).enumerated()), id: \.element.id) { i, game in
                            if i > 0 { Rectangle().fill(Theme.borderSoft).frame(height: 1) }
                            recentRow(game)
                        }
                    }
                    .panel(padding: 0)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .refreshable { await load() }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(app.dataVersion)-\(app.activeGameId ?? 0)") { await load() }
    }

    private var battleHero: some View {
        Button { app.selectedTab = .battle } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("対戦する").font(ArcanaFont.serif(24)).foregroundStyle(Theme.goldLight)
                Text("CPU対戦・オンライン対戦").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                HStack {
                    Spacer()
                    Icon(.chevron, size: 18, color: Theme.gold)
                }
            }
            .padding(.vertical, 8)
            .background(alignment: .trailing) {
                Text("戦")
                    .font(ArcanaFont.serif(120))
                    .foregroundStyle(Theme.gold.opacity(0.1))
                    .fixedSize()
                    .offset(x: 6)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipped()
            .panel(hero: true, padding: 18, fill: Theme.cardBg)
        }
        .buttonStyle(.plain)
    }

    private func resumeBanner(_ game: GameState) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(game.isWaiting ? "相手を待っている部屋があります" : "対戦中のゲームがあります")
                    .font(ArcanaFont.sans(13, weight: .semibold)).foregroundStyle(Theme.text)
                Text(game.mode == "cpu" ? "CPU対戦 · ターン\(game.turnCount ?? 1)" : "オンライン対戦")
                    .font(ArcanaFont.sans(11)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Button("再開する") { app.activeGameId = game.id }
                .buttonStyle(.arcana(.primary, height: 34, fullWidth: false))
        }
        .panel(padding: 14, fill: Theme.surface2)
    }

    private func stat(title: String, value: String, unit: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(ArcanaFont.serif(14)).foregroundStyle(Theme.text)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(ArcanaFont.number(22)).foregroundStyle(Theme.goldLight)
                    Text(unit).font(ArcanaFont.sans(11)).foregroundStyle(Theme.muted)
                }
            }
            .panel(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private func recentRow(_ game: GameSummary) -> some View {
        HStack(spacing: 10) {
            Badge(game.won ? "勝利" : "敗北", kind: game.won ? .ok : .ng)
            Text(title(for: game)).font(ArcanaFont.sans(13)).foregroundStyle(Theme.text)
            Spacer()
            Text(shortDate(game.finishedAt)).font(ArcanaFont.number(12, weight: .regular)).foregroundStyle(Theme.dim)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func title(for game: GameSummary) -> String {
        if game.mode == "cpu" {
            let label = app.rules.difficulties.first { $0.key == game.difficulty }?.label ?? ""
            return "CPU対戦（\(label)）"
        }
        return "オンライン vs \(game.opponentName)"
    }

    private func shortDate(_ iso: String?) -> String {
        guard let iso, let date = ISO8601DateFormatter().date(from: iso) else { return "" }
        return date.formatted(.dateTime.month(.defaultDigits).day())
    }

    private func load() async {
        do {
            current = try await app.api.currentGame()
            recent = try await app.api.recentGames()
            cardCount = try await app.api.cards().count
            deckCount = try await app.api.decks().count
            error = nil
        } catch {
            self.error = app.handle(error)
        }
    }
}

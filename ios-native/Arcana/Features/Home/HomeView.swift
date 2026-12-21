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
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ようこそ、召喚師").font(ArcanaFont.sans(14)).foregroundStyle(Theme.muted)
                        Text(app.user?.displayName ?? "").font(ArcanaFont.sans(28, weight: .semibold)).foregroundStyle(Theme.text)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    Spacer(minLength: 0)
                    Button { app.selectedTab = .settings } label: {
                        Text(String(app.user?.displayName.prefix(1) ?? "ア"))
                            .font(ArcanaFont.serif(20)).foregroundStyle(Theme.onGold)
                            .frame(width: 48, height: 48).background(Theme.gold, in: Circle())
                    }
                    .accessibilityLabel("設定")
                }

                if let error { ErrorBanner(message: error) }

                if let current, current.isInProgress || current.isWaiting {
                    resumeBanner(current)
                }

                battleHero

                HStack(spacing: 12) {
                    stat(title: "マイカード", text: "\(cardCount) 枚", serif: false) { app.selectedTab = .cards }
                        .frame(maxWidth: .infinity)
                    stat(title: "マイデッキ", text: "\(deckCount) 個", serif: true) { app.selectedTab = .decks }
                        .frame(width: 118)
                }

                Text("最近の対戦").font(ArcanaFont.serif(17)).tracking(1).foregroundStyle(Theme.text)
                if recent.isEmpty {
                    Text("まだ対戦の記録がありません").font(ArcanaFont.sans(13)).foregroundStyle(Theme.dim).panel()
                } else {
                    VStack(spacing: 12) {
                        ForEach(recent.prefix(5)) { game in recentRow(game) }
                    }
                    .panel()
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .refreshable { await load() }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .task(id: "\(app.dataVersion)-\(app.activeGameId ?? 0)") { await load() }
    }

    private var battleHero: some View {
        Button { app.selectedTab = .battle } label: {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("対戦する").font(ArcanaFont.sans(26, weight: .semibold)).foregroundStyle(Theme.goldLight)
                    Text("CPU対戦・オンライン対戦").font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("›").font(ArcanaFont.serif(34)).foregroundStyle(Theme.goldLight)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: 120, maxHeight: 120)
            .background(alignment: .trailing) {
                Text("戦")
                    .font(ArcanaFont.serif(120))
                    .foregroundStyle(Theme.gold.opacity(0.1))
                    .fixedSize()
                    .offset(x: 2)
                    .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .background(Theme.cardBg, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.gold, lineWidth: 1.5))
            .overlay(CornerMarks(length: 12, inset: 5).stroke(Theme.gold.opacity(0.6), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }

    private func resumeBanner(_ game: GameState) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(game.isWaiting ? "相手を待っている部屋があります" : "対戦中のゲームがあります")
                    .font(ArcanaFont.sans(15, weight: .semibold)).foregroundStyle(Theme.text)
                Text(game.mode == "cpu" ? "CPU対戦・ターン \(game.turnCount ?? 1)" : "オンライン対戦")
                    .font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button { app.activeGameId = game.id } label: {
                Text("再開する").font(ArcanaFont.sans(14, weight: .semibold)).foregroundStyle(Theme.onGold)
                    .padding(.horizontal, 16).frame(height: 36)
                    .background(Theme.gold, in: RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color(hex: 0x221B40), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.arcane.opacity(0.53), lineWidth: 1))
    }

    private func stat(title: String, text: String, serif: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(serif ? ArcanaFont.serif(15) : ArcanaFont.sans(15, weight: .semibold))
                    .tracking(serif ? 1 : 0).foregroundStyle(Theme.text)
                Text(text).font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
            }
            .panel()
        }
        .buttonStyle(.plain)
    }

    private func recentRow(_ game: GameSummary) -> some View {
        HStack(spacing: 12) {
            Badge(game.won ? "勝利" : "敗北", kind: game.won ? .ok : .ng)
            Text(title(for: game)).font(ArcanaFont.sans(15)).foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(shortDate(game.finishedAt)).font(ArcanaFont.sans(12)).foregroundStyle(Theme.dim)
        }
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

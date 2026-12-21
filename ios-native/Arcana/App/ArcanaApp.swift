import SwiftUI

@main
struct ArcanaApp: App {
    @State private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack {
            switch app.phase {
            case .launching: SplashView()
            case .signedOut: AuthFlowView().transition(.opacity)
            case .signedIn: MainTabView().transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: app.phase)
        .task { await app.bootstrap() }
    }
}

struct MainTabView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        TabView(selection: $app.selectedTab) {
            NavigationStack { HomeView() }.tag(MainTab.home)
            NavigationStack { BattleModeView() }.tag(MainTab.battle)
            NavigationStack { CardListView() }.tag(MainTab.cards)
            NavigationStack { DeckListView() }.tag(MainTab.decks)
            NavigationStack { SettingsView() }.tag(MainTab.settings)
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { ArcanaTabBar(selection: $app.selectedTab) }
        .fullScreenCover(item: Binding(
            get: { app.activeGameId.map(GameRef.init) },
            set: { app.activeGameId = $0?.id }
        )) { ref in
            BattleView(gameId: ref.id)
        }
    }
}

struct GameRef: Identifiable { let id: Int }

/// Barra de abas própria (ícones desenhados, sem SF Symbols).
struct ArcanaTabBar: View {
    @Binding var selection: MainTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                let on = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 4) {
                        Icon(tab.icon, size: 22, color: on ? Theme.gold : Theme.dim)
                        Text(tab.label)
                            .font(ArcanaFont.sans(10, weight: on ? .semibold : .regular))
                            .tracking(0.5)
                            .foregroundStyle(on ? Theme.gold : Theme.dim)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(Color(hex: 0x15131F).opacity(0.97).ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Theme.borderSoft).frame(height: 1) }
    }
}

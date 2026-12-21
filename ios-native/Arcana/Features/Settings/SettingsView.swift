import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @AppStorage("soundOn") private var soundOn = true
    @AppStorage("hapticsOn") private var hapticsOn = true
    @State private var showDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(title: "設定")

                HStack(spacing: 12) {
                    Avatar(label: String(app.user?.displayName.prefix(1) ?? "ア"), size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.user?.displayName ?? "").font(ArcanaFont.sans(15, weight: .semibold)).foregroundStyle(Theme.text)
                        Text(app.user?.email ?? "").font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                }
                .panel()

                VStack(spacing: 0) {
                    toggleRow("効果音", isOn: $soundOn)
                    divider
                    toggleRow("振動（ハプティクス）", isOn: $hapticsOn)
                }
                .panel(padding: 0)

                VStack(spacing: 0) {
                    linkRow("利用規約")
                    divider
                    linkRow("プライバシーポリシー")
                    divider
                    HStack {
                        Text("バージョン").font(ArcanaFont.sans(14)).foregroundStyle(Theme.text)
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                            .font(ArcanaFont.number(13, weight: .regular)).foregroundStyle(Theme.dim)
                    }
                    .padding(16)
                }
                .panel(padding: 0)

                #if DEBUG
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("開発者")
                    Toggle(isOn: Binding(get: { app.usingMock }, set: { app.setUseMock($0) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("テスト用サーバーを使う").font(ArcanaFont.sans(14)).foregroundStyle(Theme.text)
                            Text(app.usingMock ? "アプリ内の仮サーバー" : AppConfig.baseURL.absoluteString)
                                .font(ArcanaFont.sans(11)).foregroundStyle(Theme.dim)
                        }
                    }
                    .tint(Theme.gold)
                }
                .panel()
                #endif

                Button("ログアウト") { Task { await app.signOut() } }
                    .buttonStyle(.arcanaSecondary)
                Button("アカウントを削除") { showDelete = true }
                    .buttonStyle(.arcanaDanger)
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showDelete) {
            DeleteAccountSheet()
                .presentationDetents([.height(360)])
                .presentationBackground(Theme.surface)
        }
    }

    private var divider: some View { Rectangle().fill(Theme.borderSoft).frame(height: 1).padding(.leading, 16) }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) { Text(title).font(ArcanaFont.sans(14)).foregroundStyle(Theme.text) }
            .tint(Theme.gold)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
    }

    private func linkRow(_ title: String) -> some View {
        HStack {
            Text(title).font(ArcanaFont.sans(14)).foregroundStyle(Theme.text)
            Spacer()
            Icon(.chevron, size: 14, color: Theme.dim)
        }
        .padding(16)
    }
}

/// Tela 18: confirmação de exclusão da conta (App Store 5.1.1(v)).
struct DeleteAccountSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("アカウントを削除しますか？").font(ArcanaFont.serif(20)).foregroundStyle(Theme.text)
            Text("カード・デッキ・対戦の記録はすべて削除され、元に戻せません。続けるにはパスワードを入力してください。")
                .font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ArcanaTextField(label: "パスワード", text: $password, secure: true, contentType: .password)
            if let error { ErrorBanner(message: error) }
            HStack(spacing: 12) {
                Button("キャンセル") { dismiss() }.buttonStyle(.arcana(.ghost))
                Button {
                    Task { await delete() }
                } label: {
                    if busy { ProgressView().tint(.white) } else { Text("削除する") }
                }
                .buttonStyle(.arcana(.danger))
                .disabled(password.isEmpty || busy)
            }
        }
        .padding(24)
    }

    private func delete() async {
        busy = true
        defer { busy = false }
        do {
            try await app.deleteAccount(password: password)
            dismiss()
        } catch {
            self.error = app.handle(error)
        }
    }
}

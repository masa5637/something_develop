import SwiftUI

/// Entrada sem sessão: na primeira vez mostra o onboarding, depois o login.
/// O onboarding termina no cadastro (新規登録してはじめる) ou no login.
struct AuthFlowView: View {
    @AppStorage("arcana.onboardingDone") private var onboardingDone = false
    @State private var path: [AuthRoute] = []

    var body: some View {
        if onboardingDone {
            NavigationStack(path: $path) {
                LoginView()
                    .navigationDestination(for: AuthRoute.self) { _ in SignUpView() }
            }
            .transition(.opacity)
        } else {
            OnboardingView { finish in
                path = finish == .signUp ? [.signUp] : []
                withAnimation(.easeOut(duration: 0.3)) { onboardingDone = true }
            }
            .transition(.opacity)
        }
    }
}

enum AuthRoute: Hashable { case signUp }

struct LoginView: View {
    @Environment(AppState.self) private var app
    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("ARCANA")
                    .font(ArcanaFont.serif(30))
                    .tracking(8)
                    .foregroundStyle(Theme.gold)
                    .padding(.top, 48)
                VStack(alignment: .leading, spacing: 6) {
                    Text("ログイン").font(ArcanaFont.serif(28)).foregroundStyle(Theme.text)
                    Text("おかえりなさい、召喚師").font(ArcanaFont.sans(13)).foregroundStyle(Theme.muted)
                }
                ArcanaTextField(label: "メールアドレス", text: $email, placeholder: "summoner@example.com",
                                keyboard: .emailAddress, contentType: .username)
                ArcanaTextField(label: "パスワード", text: $password, secure: true, contentType: .password)
                if let error { ErrorBanner(message: error) }
                Button {
                    Task { await submit() }
                } label: {
                    if busy { ProgressView().tint(Theme.onGold) } else { Text("ログイン") }
                }
                .buttonStyle(.arcanaPrimary)
                .disabled(busy || email.isEmpty || password.isEmpty)

                NavigationLink {
                    SignUpView()
                } label: {
                    Text("新規登録はこちら")
                }
                .buttonStyle(.arcanaSecondary)

                if app.usingMock {
                    Text("テスト用サーバーで動いています（demo@arcana.app / password）")
                        .font(ArcanaFont.sans(11))
                        .foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity)
                        .onTapGesture { email = "demo@arcana.app"; password = "password" }
                }
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func submit() async {
        busy = true
        defer { busy = false }
        error = nil
        do {
            try await app.signIn(email: email, password: password)
        } catch {
            self.error = app.handle(error)
        }
    }
}

struct SignUpView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(title: "新規登録", subtitle: "召喚師として登録しましょう", backLabel: "ログイン", onBack: { dismiss() })
                    .padding(.top, 12)
                ArcanaTextField(label: "ユーザー名", text: $username, placeholder: "アルカナ使い", contentType: .nickname)
                ArcanaTextField(label: "メールアドレス", text: $email, placeholder: "summoner@example.com",
                                keyboard: .emailAddress, contentType: .emailAddress)
                ArcanaTextField(label: "パスワード", text: $password, placeholder: "6文字以上", secure: true, contentType: .newPassword)
                ArcanaTextField(label: "パスワード（確認）", text: $confirmation, secure: true, contentType: .newPassword)
                if let error { ErrorBanner(message: error) }
                Button {
                    Task { await submit() }
                } label: {
                    if busy { ProgressView().tint(Theme.onGold) } else { Text("登録する") }
                }
                .buttonStyle(.arcanaPrimary)
                .disabled(busy || email.isEmpty || password.isEmpty)
                Text("登録すると利用規約とプライバシーポリシーに同意したものとみなされます。")
                    .font(ArcanaFont.sans(11))
                    .foregroundStyle(Theme.dim)
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .arcanaBackground()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func submit() async {
        busy = true
        defer { busy = false }
        error = nil
        do {
            try await app.signUp(email: email, password: password, confirmation: confirmation, username: username)
        } catch {
            self.error = app.handle(error)
        }
    }
}

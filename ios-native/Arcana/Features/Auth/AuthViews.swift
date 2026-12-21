import SwiftUI

/// Logo ARCANA com o selo (círculo duplo + estrela), como na tela 01.
struct ArcanaSeal: View {
    var size: CGFloat = 220

    var body: some View {
        ZStack {
            Circle().stroke(Theme.gold.opacity(0.55), lineWidth: 1)
            Circle().stroke(Theme.gold.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [2, 4])).padding(size * 0.06)
            StarShape().stroke(Theme.gold.opacity(0.35), lineWidth: 1).padding(size * 0.12)
            Text("ARCANA")
                .font(ArcanaFont.serif(size * 0.17))
                .tracking(size * 0.03)
                .foregroundStyle(Theme.gold)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ARCANA")
    }
}

nonisolated struct StarShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        let points = (0..<5).map { i -> CGPoint in
            let a = -Double.pi / 2 + Double(i) * 4 * Double.pi / 5
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
        p.move(to: points[0])
        points.dropFirst().forEach { p.addLine(to: $0) }
        p.closeSubpath()
        return p
    }
}

struct SplashView: View {
    @State private var progress: CGFloat = 0.1

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            ArcanaSeal(size: 240)
            Text("カードを創り、デッキを組み、召喚師と戦え")
                .font(ArcanaFont.sans(12))
                .tracking(1)
                .foregroundStyle(Theme.muted)
            Spacer()
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.borderSoft)
                Rectangle().fill(Theme.gold).frame(width: 90 * progress)
            }
            .frame(width: 90, height: 2)
            .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity)
        .arcanaBackground()
        .onAppear { withAnimation(.easeInOut(duration: 0.9)) { progress = 1 } }
    }
}

struct AuthFlowView: View {
    var body: some View {
        NavigationStack { LoginView() }
    }
}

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

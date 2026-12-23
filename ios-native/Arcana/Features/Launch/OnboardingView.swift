import SwiftUI

/// Onboarding (telas 00e a 00h do FigCraft). Aparece só na primeira vez,
/// antes do login. Termina indo para o cadastro ou para o login.
struct OnboardingView: View {
    enum Finish { case signUp, login }
    var onFinish: (Finish) -> Void

    @State private var page = 0
    private let lastPage = 3

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("スキップ") { withAnimation { page = lastPage } }
                    .font(ArcanaFont.sans(15))
                    .foregroundStyle(Theme.gold)
                    .opacity(page < lastPage ? 1 : 0)
                    .disabled(page == lastPage)
            }
            .padding(.horizontal, 24)
            .frame(height: 44)

            TabView(selection: $page) {
                OnboardingPage(title: "カードを創ろう",
                               body: "モンスターや魔法を自由に描いて、\n自分だけのオリジナルカードを作れます。") {
                    CreateIllustration()
                }.tag(0)
                OnboardingPage(title: "デッキを組もう",
                               body: "作ったカードを集めて、\n自分だけのデッキを組みましょう。") {
                    DeckIllustration()
                }.tag(1)
                OnboardingPage(title: "召喚師と戦おう",
                               body: "CPUと練習したり、\nオンラインで他の召喚師と対戦できます。") {
                    BattleIllustration()
                }.tag(2)
                WelcomePage().tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            bottom
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .animation(.easeOut(duration: 0.2), value: page)
        }
        .arcanaBackground()
    }

    @ViewBuilder private var bottom: some View {
        if page < lastPage {
            VStack(spacing: 36) {
                PageDots(count: lastPage, current: page)
                Button(page == lastPage - 1 ? "はじめる" : "次へ") {
                    withAnimation { page += 1 }
                }
                .buttonStyle(.arcanaPrimary)
            }
        } else {
            VStack(spacing: 14) {
                Button("新規登録してはじめる") { onFinish(.signUp) }
                    .buttonStyle(.arcanaPrimary)
                Button("ログイン") { onFinish(.login) }
                    .buttonStyle(.arcanaSecondary)
            }
        }
    }
}

private struct OnboardingPage<Art: View>: View {
    let title: String
    let body_: String
    let art: Art

    init(title: String, body: String, @ViewBuilder art: () -> Art) {
        self.title = title
        self.body_ = body
        self.art = art()
    }

    var body: some View {
        VStack(spacing: 0) {
            art
                .frame(height: 360)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 24)
            Text(title)
                .font(ArcanaFont.serif(28, bold: false))
                .foregroundStyle(Theme.text)
            Text(body_)
                .font(ArcanaFont.sans(15))
                .lineSpacing(9)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.muted)
                .padding(.top, 20)
                .padding(.horizontal, 32)
            Spacer(minLength: 16)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            IconCardsView(size: 230)
            Text("ARCANA")
                .font(ArcanaFont.serif(40, bold: false))
                .tracking(12)
                .foregroundStyle(Theme.goldLight)
                .padding(.top, 24)
            Text("さあ、召喚師としての旅をはじめよう。\nカードやデッキはアカウントに保存されます。")
                .font(ArcanaFont.sans(15))
                .lineSpacing(9)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.muted)
                .padding(.top, 20)
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Theme.gold : Color(hex: 0x3A3354))
                    .frame(width: i == current ? 24 : 8, height: 8)
            }
        }
        .animation(.easeOut(duration: 0.25), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(current + 1) / \(count)")
    }
}

// MARK: - Ilustrações (cartas de exemplo, iguais às do FigCraft)

private enum SampleCards {
    static let dragon = Card(id: -1, name: "蒼焔のドラゴン", cardType: .monster, tier: 200,
                             attack: 150, defense: 50, effectTarget: nil, effectAction: nil,
                             effectValue: nil, effectDescription: nil, cost: 3, imageUrl: nil)
    static let thunder = Card(id: -2, name: "雷刃の呪文", cardType: .spell, tier: nil,
                              attack: nil, defense: nil, effectTarget: nil, effectAction: nil,
                              effectValue: 100, effectDescription: "相手モンスター1体に100のダメージ",
                              cost: 2, imageUrl: nil)
}

private struct CreateIllustration: View {
    var body: some View {
        ZStack {
            CardView(card: SampleCards.thunder, width: 165)
                .rotationEffect(.degrees(10))
                .offset(x: 50, y: -22)
            CardView(card: SampleCards.dragon, width: 165)
                .rotationEffect(.degrees(-6))
                .offset(x: -32, y: 14)
            Sparkle(size: 30, color: Theme.goldLight).offset(x: 120, y: -140)
            Sparkle(size: 18, color: Theme.arcane).offset(x: -132, y: -118)
            Sparkle(size: 20, color: Theme.defense).offset(x: 135, y: 128)
        }
    }
}

private struct DeckIllustration: View {
    var body: some View {
        ZStack {
            CardView(card: SampleCards.dragon, width: 143)
                .rotationEffect(.degrees(-14))
                .offset(x: -70, y: 22)
            CardView(card: SampleCards.thunder, width: 143)
                .rotationEffect(.degrees(14))
                .offset(x: 70, y: 0)
            CardView(card: SampleCards.dragon, width: 143)
                .offset(y: -10)
        }
    }
}

private struct BattleIllustration: View {
    var body: some View {
        ZStack {
            CardView(card: SampleCards.dragon, width: 143)
                .rotationEffect(.degrees(-8))
                .offset(x: -100, y: 0)
            CardView(card: SampleCards.thunder, width: 143)
                .rotationEffect(.degrees(8))
                .offset(x: 100, y: -14)
            Text("VS")
                .font(ArcanaFont.serif(34, bold: false))
                .tracking(4)
                .foregroundStyle(Theme.goldLight)
                .offset(y: 10)
        }
    }
}

private struct Sparkle: View {
    let size: CGFloat
    let color: Color
    var body: some View {
        FourPointStar().fill(color).frame(width: size, height: size)
    }
}

#Preview { OnboardingView { _ in } }

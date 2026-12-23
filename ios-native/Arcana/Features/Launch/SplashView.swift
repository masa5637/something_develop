import SwiftUI

/// As três cartas do ícone do app (案2 カードの扇), sem o fundo do ícone.
/// Desenhadas num quadro de 512 × 512, como no FigCraft, e escaladas por `size`.
/// - open: 0 = cartas laterais escondidas atrás da carta do meio, 1 = leque aberto.
/// - star: 0 = sem estrela, 1 = estrela no lugar.
/// - glow: brilho roxo atrás das cartas (só na abertura).
struct IconCardsView: View {
    var size: CGFloat = 280
    var open: CGFloat = 1
    var star: CGFloat = 1
    var glow: CGFloat = 1

    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.arcane.opacity(0.33), Theme.arcane.opacity(0)],
                           center: .center, startRadius: 0, endRadius: 200)
                .frame(width: 400, height: 400)
                .offset(y: 34)
                .opacity(glow)

            sideCard(fill: Color(hex: 0x1C1428), stroke: Theme.arcane)
                .rotationEffect(.degrees(-16 * open))
                .offset(x: -75 * open)
            sideCard(fill: Color(hex: 0x151B2C), stroke: Theme.defense)
                .rotationEffect(.degrees(16 * open))
                .offset(x: 75 * open)

            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [Color(hex: 0x221C36), Color(hex: 0x14111F)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.gold, lineWidth: 7))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.gold.opacity(0.4), lineWidth: 2).padding(16))
                .frame(width: 200, height: 290)

            FourPointStar()
                .fill(LinearGradient(colors: [Color(hex: 0xF7EBC0), Theme.gold], startPoint: .top, endPoint: .bottom))
                .frame(width: 100, height: 100)
                .scaleEffect(star)
                .rotationEffect(.degrees(-90 * (1 - star)))
                .opacity(star)
        }
        .frame(width: 512, height: 512)
        .scaleEffect(size / 512)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func sideCard(fill: Color, stroke: Color) -> some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(stroke, lineWidth: 5))
            .frame(width: 170, height: 250)
    }
}

/// Estrela de 4 pontas do ícone (raio interno 30%).
nonisolated struct FourPointStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let inner = r * 0.3
        var p = Path()
        for i in 0..<8 {
            let a = -Double.pi / 2 + Double(i) * Double.pi / 4
            let rr = i.isMultiple(of: 2) ? r : inner
            let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}

/// Splash animada (telas 00a a 00d do FigCraft), cerca de 2,4 s:
/// 0,0 s a carta do meio surge pequena → 0,5 s no tamanho certo →
/// 1,0 s o leque abre com mola e a estrela gira e brilha →
/// 1,6 s as cartas sobem e aparecem ARCANA e a frase.
struct SplashView: View {
    /// Duração total que o AppState espera antes de sair da splash.
    static let duration: Duration = .milliseconds(2400)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appear: CGFloat = 0
    @State private var open: CGFloat = 0
    @State private var star: CGFloat = 0
    @State private var lift: CGFloat = 0
    @State private var title: CGFloat = 0

    var body: some View {
        ZStack {
            IconCardsView(size: 282, open: open, star: star, glow: star)
                .scaleEffect(0.72 + 0.28 * appear)
                .opacity(Double(appear))
                .offset(y: -81 * lift)

            VStack(spacing: 18) {
                Text("ARCANA")
                    .font(ArcanaFont.serif(44, bold: false))
                    .tracking(12)
                    .foregroundStyle(Theme.goldLight)
                Text("カードを創り、デッキを組み、召喚師と戦え")
                    .font(ArcanaFont.sans(14))
                    .foregroundStyle(Theme.muted)
            }
            .opacity(Double(title))
            .offset(y: 123 + 12 * (1 - title))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .arcanaBackground()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ARCANA")
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            appear = 1; open = 1; star = 1; lift = 1
            withAnimation(.easeOut(duration: 0.4)) { title = 1 }
            return
        }
        withAnimation(.easeOut(duration: 0.5)) { appear = 1 }
        try? await Task.sleep(for: .milliseconds(500))
        withAnimation(.spring(response: 0.55, dampingFraction: 0.62)) { open = 1 }
        withAnimation(.easeOut(duration: 0.6).delay(0.1)) { star = 1 }
        try? await Task.sleep(for: .milliseconds(650))
        withAnimation(.easeInOut(duration: 0.55)) { lift = 1 }
        withAnimation(.easeOut(duration: 0.5).delay(0.2)) { title = 1 }
    }
}

#Preview { SplashView() }

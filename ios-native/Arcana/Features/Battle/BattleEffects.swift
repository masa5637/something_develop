import SwiftUI

// Efeitos visuais da batalha, iguais aos frames B02 a B11 do FigCraft.
// Medidas em pontos do frame de 390 de largura; `s` escala pelo tamanho real da carta (64 no design).
// Regra do design: brilho só aqui, e cada efeito dura menos de 1 segundo.

private let spellLight = Color(hex: 0xC9A8FF)
private let shieldLight = Color(hex: 0xCFE4FF)

// MARK: - Efeitos presos a uma carta do campo

struct SlotEffects: View {
    let vm: BattleViewModel
    let key: SlotKey
    let width: CGFloat

    private var s: CGFloat { width / 64 }

    var body: some View {
        ZStack {
            switch vm.slotFX[key] {
            case .summon: SummonFX(s: s)
            case .hit: HitFX(s: s)
            case .guarded(let atk, let def, let fromBelow): GuardFX(s: s, atk: atk, def: def, fromBelow: fromBelow)
            case .spell(let strike): SpellHitFX(s: s, strike: strike)
            case .destroy(let refund): DestroyFX(s: s, refund: refund)
            case nil: EmptyView()
            }
            ForEach(vm.floats.filter { $0.anchor == .slot(key) }) { item in
                FloatingNumber(item: item, size: item.big ? (item.kind == .spell ? 36 : 40) : 22)
                    .offset(y: -78 * s)
            }
        }
        .frame(width: width, height: width * 90 / 64)
        .allowsHitTesting(false)
    }
}

/// B02: coluna de luz, três anéis, faíscas e "召喚！".
private struct SummonFX: View {
    let s: CGFloat
    @State private var go = false

    private let sparks: [(CGFloat, CGFloat, CGFloat)] = [
        (-40, -30, 12), (42, -50, 10), (-30, 80, 8), (36, 70, 12), (0, -90, 10), (-55, 20, 6), (56, 10, 8),
    ]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 35 * s)
                .fill(LinearGradient(stops: [
                    .init(color: Theme.goldLight.opacity(0), location: 0),
                    .init(color: Theme.goldLight.opacity(0.6), location: 0.5),
                    .init(color: Theme.gold.opacity(0), location: 1),
                ], startPoint: .top, endPoint: .bottom))
                .frame(width: 70 * s, height: 330 * s)
                .scaleEffect(x: go ? 1 : 0.4, y: go ? 1 : 0.2)
                .opacity(go ? 1 : 0)
            ring(116, Theme.gold, 2)
            ring(148, Theme.goldLight, 1, dash: true).opacity(0.7)
            ring(88, Theme.arcane, 1.5).opacity(0.8)
            ForEach(0..<sparks.count, id: \.self) { i in
                let (x, y, d) = sparks[i]
                Circle()
                    .fill(RadialGradient(colors: [Theme.goldLight, Theme.goldLight.opacity(0)], center: .center, startRadius: 0, endRadius: d * s / 2))
                    .frame(width: d * s, height: d * s)
                    .offset(x: x * s * (go ? 1.15 : 0.3), y: y * s * (go ? 1.15 : 0.3))
                    .opacity(go ? 1 : 0)
            }
            Text("召喚！")
                .font(ArcanaFont.serif(26 * s))
                .foregroundStyle(Theme.goldLight)
                .shadow(color: Theme.gold.opacity(0.8), radius: 8)
                .fixedSize()
                .offset(y: (go ? -86 : -70) * s)
                .opacity(go ? 1 : 0)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.35)) { go = true } }
    }

    private func ring(_ d: CGFloat, _ color: Color, _ w: CGFloat, dash: Bool = false) -> some View {
        Circle()
            .stroke(color, style: StrokeStyle(lineWidth: w, dash: dash ? [5, 4] : []))
            .frame(width: d * s, height: d * s)
            .scaleEffect(go ? 1.15 : 0.6)
            .opacity(go ? 1 : 0.4)
            .shadow(color: color.opacity(0.6), radius: 6)
    }
}

/// B04: clarão vermelho, estrela de impacto e três cortes.
private struct HitFX: View {
    let s: CGFloat
    @State private var go = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10 * s)
                .fill(Theme.attack.opacity(0.33))
                .frame(width: 64 * s, height: 90 * s)
                .rotationEffect(.degrees(7))
                .opacity(go ? 1 : 0)
            BurstStar(points: 14, inner: 0.42)
                .fill(RadialGradient(colors: [.white, Theme.attack.opacity(0)], center: .center, startRadius: 0, endRadius: 70 * s))
                .frame(width: 140 * s, height: 140 * s)
                .scaleEffect(go ? 1 : 0.3)
            slash(150, y: 12, opacity: 1)
            slash(120, x: -10, y: -12, opacity: 0.7)
            slash(110, x: 12, y: 24, opacity: 0.6)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.18)) { go = true } }
    }

    private func slash(_ w: CGFloat, x: CGFloat = 0, y: CGFloat, opacity: Double) -> some View {
        Capsule()
            .fill(LinearGradient(stops: [
                .init(color: .white.opacity(0), location: 0),
                .init(color: .white, location: 0.33),
                .init(color: Theme.attack, location: 0.67),
                .init(color: Theme.attack.opacity(0), location: 1),
            ], startPoint: .leading, endPoint: .trailing))
            .frame(width: w * s, height: 6 * s)
            .scaleEffect(x: go ? 1 : 0, anchor: .leading)
            .rotationEffect(.degrees(-35))
            .offset(x: x * s, y: y * s)
            .opacity(opacity)
            .shadow(color: Theme.attack.opacity(0.7), radius: 6)
    }
}

/// B05: escudo hexagonal azul, "ガード！" e a conta que deu 0.
private struct GuardFX: View {
    let s: CGFloat
    let atk: Int
    let def: Int
    let fromBelow: Bool
    @State private var go = false
    @State private var settle = false

    var body: some View {
        let dir: CGFloat = fromBelow ? 1 : -1
        ZStack {
            Circle().stroke(Theme.defense, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(width: 124 * s, height: 124 * s).opacity(0.6)
                .offset(y: 66 * s * dir)
                .scaleEffect(go ? 1 : 0.6)
            Circle().stroke(shieldLight, lineWidth: 2)
                .frame(width: 92 * s, height: 92 * s).opacity(0.9)
                .offset(y: 66 * s * dir)
                .scaleEffect(go ? 1 : 0.6)
            BurstStar(points: 8, inner: 0.42)
                .fill(RadialGradient(colors: [.white, Theme.defense.opacity(0)], center: .center, startRadius: 0, endRadius: 30 * s))
                .frame(width: 60 * s, height: 60 * s)
                .offset(y: 66 * s * dir)
                .scaleEffect(go ? 1 : 0.2)
            ZStack {
                Hexagon(pointyTop: true)
                    .fill(RadialGradient(colors: [Theme.defense.opacity(0.06), Theme.defense.opacity(0.4)], center: .center, startRadius: 0, endRadius: 60 * s))
                Hexagon(pointyTop: true).stroke(shieldLight, lineWidth: 2.5)
                VStack(spacing: 0) {
                    Text("ガード！").font(ArcanaFont.sans(18 * s, weight: .semibold)).foregroundStyle(.white)
                    Text("DEF \(def)").font(ArcanaFont.number(12 * s, weight: .bold)).foregroundStyle(shieldLight)
                }
                .fixedSize()
                .shadow(color: .black.opacity(0.6), radius: 3)
            }
            .frame(width: 110 * s, height: 120 * s)
            .shadow(color: Theme.defense.opacity(0.8), radius: 12)
            .scaleEffect(settle ? 1 : (go ? 1.05 : 0.8))
            Text("0")
                .font(ArcanaFont.number(30 * s, weight: .heavy))
                .foregroundStyle(Theme.defense)
                .shadow(color: Theme.defense.opacity(0.7), radius: 8)
                .fixedSize()
                .offset(x: 51 * s, y: -62 * s)
            Text("ATK \(atk) − DEF \(def) → 0")
                .font(ArcanaFont.sans(11 * s, weight: .semibold))
                .foregroundStyle(Theme.text)
                .shadow(color: .black, radius: 2)
                .fixedSize()
                .offset(y: 72 * s * dir)
        }
        .opacity(go ? 1 : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.25)) { go = true }
            withAnimation(.spring(duration: 0.2).delay(0.22)) { settle = true }
        }
    }
}

/// B07 no alvo: círculo mágico girando e o raio (quando a magia causa dano ou enfraquece).
private struct SpellHitFX: View {
    let s: CGFloat
    let strike: Bool
    @State private var go = false

    var body: some View {
        ZStack {
            MagicCircle(size: 124 * s, spin: go)
                .scaleEffect(go ? 1 : 0.5)
            if strike {
                LightningBolt()
                    .fill(LinearGradient(colors: [.white, spellLight], startPoint: .top, endPoint: .bottom))
                    .frame(width: 70 * s, height: 160 * s)
                    .shadow(color: Theme.arcane, radius: 10)
                    .offset(x: 25 * s, y: (go ? -70 : -120) * s)
                    .opacity(go ? 1 : 0)
            }
        }
        .opacity(go ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.22)) { go = true } }
    }
}

/// B08: a carta se parte em lascas, estrela roxa, "破壊！" e a cota de custo devolvida.
private struct DestroyFX: View {
    let s: CGFloat
    let refund: Int
    @State private var go = false

    // (x, y, largura, altura, rotação, opacidade) a partir do centro da carta.
    private let shards: [(CGFloat, CGFloat, CGFloat, CGFloat, Double, Double)] = [
        (-50, 38, 17, 23, -31, 0.8), (-53, -53, 14, 16, -32, 0.6), (-31, 19, 19, 15, -67, 0.8),
        (47, -48, 18, 19, 3, 1), (48, -27, 10, 22, 21, 1), (18, 38, 19, 23, -25, 1),
        (12, -32, 20, 26, 25, 1), (-49, 63, 25, 22, -70, 0.8), (13, 31, 10, 23, -9, 0.6),
        (-5, 16, 16, 27, -3, 0.8), (-28, -22, 24, 19, 4, 1),
    ]

    var body: some View {
        ZStack {
            BurstStar(points: 10, inner: 0.35)
                .fill(RadialGradient(colors: [.white.opacity(0.8), Theme.arcane.opacity(0)], center: .center, startRadius: 0, endRadius: 60 * s))
                .frame(width: 120 * s, height: 120 * s)
                .scaleEffect(go ? 1 : 0.3)
            ForEach(0..<shards.count, id: \.self) { i in
                let (x, y, w, h, r, o) = shards[i]
                Rectangle()
                    .fill(LinearGradient(colors: [Color(hex: 0x5A4890), Theme.surface2], startPoint: .top, endPoint: .bottom))
                    .overlay(Rectangle().strokeBorder(Theme.gold.opacity(0.67), lineWidth: 1))
                    .frame(width: w * s, height: h * s)
                    .rotationEffect(.degrees(go ? r : 0))
                    .offset(x: x * s * (go ? 1.2 : 0.2), y: y * s * (go ? 1.2 : 0.2))
                    .opacity(o)
            }
            Text("破壊！")
                .font(ArcanaFont.serif(30 * s))
                .foregroundStyle(.white)
                .shadow(color: Theme.arcane, radius: 10)
                .fixedSize()
                .offset(y: 77 * s)
            if refund > 0 {
                Text("＋\(refund) コスト")
                    .font(ArcanaFont.sans(12 * s, weight: .semibold))
                    .foregroundStyle(Theme.defense)
                    .padding(.horizontal, 10 * s)
                    .frame(height: 24 * s)
                    .background(Theme.bgDeep.opacity(0.9), in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.defense, lineWidth: 1))
                    .fixedSize()
                    .offset(x: 6 * s, y: (go ? -79 : -60) * s)
            }
        }
        .opacity(go ? 1 : 0)
        .onAppear { withAnimation(.easeOut(duration: 0.3)) { go = true } }
    }
}

// MARK: - Efeitos no avatar do jogador

/// Fica sobre o painel do jogador: estrela do golpe direto (B06), círculo da magia e o número grande.
struct PlayerEffects: View {
    let vm: BattleViewModel
    let side: SlotKey.Side

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ZStack {
                switch vm.playerFX[side] {
                case .direct:
                    BurstStar(points: 12, inner: 0.42)
                        .fill(RadialGradient(colors: [.white, Theme.attack.opacity(0)], center: .center, startRadius: 0, endRadius: 56))
                        .frame(width: 112, height: 112)
                        .transition(.scale(scale: 0.3).combined(with: .opacity))
                case .spell:
                    MagicCircle(size: 76, spin: true).transition(.scale(scale: 0.5).combined(with: .opacity))
                case nil: EmptyView()
                }
            }
            .frame(width: 48, height: 48)
            ForEach(vm.floats.filter { $0.anchor == .player(side) }) { item in
                FloatingNumber(item: item, size: item.big ? 52 : 36)
                    .offset(x: 134, y: 36)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Efeitos da tela inteira

/// Vinheta do golpe direto (B06), carta de magia no centro (B07) e faixa de turno.
struct EffectsOverlay: View {
    let vm: BattleViewModel

    var body: some View {
        ZStack {
            if vm.vignette {
                Rectangle()
                    .strokeBorder(Color(hex: 0xE04030).opacity(0.53), lineWidth: 70)
                    .blur(radius: 45)
                    .ignoresSafeArea()
                    .modifier(PulseOpacity())
                    .transition(.opacity)
            }
            if let spell = vm.spellCast { SpellCast(card: spell).transition(.opacity) }
            if let banner = vm.banner {
                Text(banner)
                    .font(ArcanaFont.serif(26)).tracking(4)
                    .foregroundStyle(banner == "あなたのターン" ? Theme.goldLight : Theme.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(colors: [.clear, Theme.bgDeep.opacity(0.92), Theme.bgDeep.opacity(0.92), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                    .overlay(alignment: .top) { Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 1) }
                    .overlay(alignment: .bottom) { Rectangle().fill(Theme.gold.opacity(0.5)).frame(height: 1) }
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: vm.banner)
        .animation(.easeOut(duration: 0.2), value: vm.vignette)
        .allowsHitTesting(false)
    }
}

/// B07: tela escurecida, a carta usada inclinada no centro e o nome embaixo.
private struct SpellCast: View {
    let card: Card
    @State private var show = false

    var body: some View {
        ZStack {
            Color(hex: 0x0B061A).opacity(0.53).ignoresSafeArea()
            VStack(spacing: 12) {
                CardView(card: card, width: 110)
                    .shadow(color: Theme.arcane.opacity(0.7), radius: 18)
                    .rotationEffect(.degrees(-6))
                Text(card.name)
                    .font(ArcanaFont.serif(22))
                    .foregroundStyle(Color(hex: 0xE8DAFF))
                    .shadow(color: Theme.arcane, radius: 8)
            }
            .scaleEffect(show ? 1 : 0.7)
            .offset(y: show ? 0 : 30)
        }
        .opacity(show ? 1 : 0)
        .onAppear { withAnimation(.spring(duration: 0.3)) { show = true } }
    }
}

/// Faixa no meio do campo: escolher alvo (B03) e golpe direto (B06).
struct BattleCallout: View {
    let title: String
    let subtitle: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(ArcanaFont.sans(16, weight: .semibold)).foregroundStyle(color)
            Text(subtitle).font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(width: 300)
        .background(Theme.bgDeep.opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.5), radius: 12, y: 4)
        .allowsHitTesting(false)
    }
}

/// B09: caixa "相手のターン" com os três pontos andando.
struct ThinkingBox: View {
    let cpu: Bool
    @State private var phase = 0

    var body: some View {
        VStack(spacing: 8) {
            Text("相手のターン").font(ArcanaFont.sans(18, weight: .semibold)).foregroundStyle(Theme.text)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Circle().fill(Theme.attack.opacity([1, 0.67, 0.33][(i + 3 - phase) % 3]))
                        .frame(width: 8, height: 8)
                }
                Text(cpu ? "CPUが考えています" : "相手が考えています")
                    .font(ArcanaFont.sans(12)).foregroundStyle(Theme.muted)
            }
        }
        .padding(14)
        .frame(width: 240)
        .background(Theme.bgDeep.opacity(0.9), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.attack.opacity(0.53), lineWidth: 1))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(350))
                withAnimation(.easeInOut(duration: 0.2)) { phase = (phase + 1) % 3 }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// B03: anel vermelho tracejado girando em volta de cada alvo possível.
struct TargetRing: View {
    let width: CGFloat
    @State private var turn = false

    var body: some View {
        Circle()
            .stroke(Theme.attack, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            .frame(width: 100 * width / 64, height: 100 * width / 64)
            .rotationEffect(.degrees(turn ? 360 : 0))
            .onAppear { withAnimation(.linear(duration: 4).repeatForever(autoreverses: false)) { turn = true } }
            .allowsHitTesting(false)
    }
}

// MARK: - Peças

/// Número de dano/cura que sobe e some, com a conta embaixo quando houver (B04).
struct FloatingNumber: View {
    let item: FloatNumber
    var size: CGFloat
    @State private var up = false

    private var color: Color {
        switch item.kind {
        case .damage: Theme.attack
        case .heal: Theme.heal
        case .buff: Theme.goldLight
        case .debuff: spellLight
        case .spell: Theme.arcane
        }
    }

    var body: some View {
        VStack(spacing: 2) {
            Text(item.text)
                .font(ArcanaFont.number(size, weight: .heavy))
                .foregroundStyle(color)
                .shadow(color: color.opacity(0.7), radius: 10)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 2)
            if let detail = item.detail {
                Text(detail)
                    .font(ArcanaFont.sans(11, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .shadow(color: .black, radius: 2)
            }
        }
        .fixedSize()
        .scaleEffect(up ? 1 : 0.6)
        .offset(y: up ? -12 : 10)
        .opacity(up ? 1 : 0)
        .onAppear { withAnimation(.spring(duration: 0.3)) { up = true } }
    }
}

/// Círculo mágico roxo (três anéis e o selo de 6 pontas), igual ao B07.
struct MagicCircle: View {
    let size: CGFloat
    var spin: Bool
    @State private var turn = false

    var body: some View {
        let k = size / 124
        ZStack {
            Circle().stroke(Theme.arcane, lineWidth: 1).frame(width: 152 * k, height: 152 * k).opacity(0.5)
            Circle().stroke(Theme.arcane, lineWidth: 2.5).frame(width: 124 * k, height: 124 * k)
            Circle().stroke(spellLight, style: StrokeStyle(lineWidth: 1, dash: [3, 5])).frame(width: 100 * k, height: 100 * k)
            BurstStar(points: 6, inner: 0.55).stroke(spellLight, lineWidth: 1.2)
                .frame(width: 104 * k, height: 104 * k).opacity(0.9)
        }
        .shadow(color: Theme.arcane.opacity(0.8), radius: 12)
        .rotationEffect(.degrees(turn ? 60 : 0))
        .onAppear { if spin { withAnimation(.linear(duration: 0.9)) { turn = true } } }
    }
}

/// Estrela de N pontas (as "burst" do FigCraft).
nonisolated struct BurstStar: Shape {
    var points: Int
    var inner: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        var p = Path()
        for i in 0..<(points * 2) {
            let a = -Double.pi / 2 + Double(i) * Double.pi / Double(points)
            let k = i.isMultiple(of: 2) ? 1 : inner
            let pt = CGPoint(x: c.x + rx * k * cos(a), y: c.y + ry * k * sin(a))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

nonisolated struct Hexagon: Shape {
    var pointyTop = false

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        for i in 0..<6 {
            let a = (pointyTop ? -Double.pi / 2 : 0) + Double(i) * Double.pi / 3
            let pt = CGPoint(x: c.x + rect.width / 2 * cos(a), y: c.y + rect.height / 2 * sin(a))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Raio do B07 (caindo de cima para o alvo).
nonisolated struct LightningBolt: Shape {
    func path(in rect: CGRect) -> Path {
        let pts: [(CGFloat, CGFloat)] = [
            (0.62, 0), (0.18, 0.52), (0.46, 0.52), (0.30, 1), (0.86, 0.40), (0.56, 0.40), (0.80, 0),
        ]
        var p = Path()
        for (i, (x, y)) in pts.enumerated() {
            let pt = CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Pulso da vinheta vermelha.
private struct PulseOpacity: ViewModifier {
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0.6)
            .onAppear { withAnimation(.easeInOut(duration: 0.2).repeatCount(4, autoreverses: true)) { on = true } }
    }
}

/// Tremida curta da carta atingida.
struct ShakeEffect: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(active ? -3 : 0))
            .offset(x: active ? -5 : 0)
            .animation(active ? .linear(duration: 0.06).repeatCount(5, autoreverses: true) : .easeOut(duration: 0.1), value: active)
    }
}

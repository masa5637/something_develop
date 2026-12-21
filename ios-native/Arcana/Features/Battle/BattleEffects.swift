import SwiftUI

// Efeitos visuais da batalha (página "Batalha e efeitos" do FigCraft).
// Regra do design: brilho só aqui, e cada efeito dura menos de 1 segundo.

/// Efeitos presos a uma carta do campo: corte (B04), escudo (B05), invocação (B02), números.
struct SlotEffects: View {
    let vm: BattleViewModel
    let key: SlotKey

    var body: some View {
        ZStack {
            if vm.summonFlash.contains(key) { SummonRing() }
            if vm.slash.contains(key) { SlashMark().transition(.opacity) }
            if vm.shield.contains(key) { HexShield().transition(.scale(scale: 0.7).combined(with: .opacity)) }
            ForEach(vm.floats.filter { $0.anchor == .slot(key) }) { item in
                FloatingNumber(item: item, size: 28)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Efeitos da tela inteira: golpe direto (B06), magia (B07), faixa de turno (B09) e números no avatar.
struct EffectsOverlay: View {
    let vm: BattleViewModel

    var body: some View {
        ZStack {
            if vm.vignette {
                Rectangle()
                    .fill(.clear)
                    .overlay(
                        RadialGradient(colors: [.clear, Color(hex: 0xE04030).opacity(0.55)], center: .center, startRadius: 160, endRadius: 520)
                    )
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            if let spell = vm.spellCast { SpellCircle(card: spell).transition(.opacity) }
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
            VStack {
                floatColumn(.opponent).padding(.top, 70)
                Spacer()
                floatColumn(.me).padding(.bottom, 330)
            }
        }
        .animation(.easeOut(duration: 0.25), value: vm.banner)
        .animation(.easeOut(duration: 0.2), value: vm.vignette)
        .allowsHitTesting(false)
    }

    private func floatColumn(_ side: SlotKey.Side) -> some View {
        ZStack {
            ForEach(vm.floats.filter { $0.anchor == .player(side) }) { item in
                FloatingNumber(item: item, size: 46)
            }
        }
        .frame(height: 60)
    }
}

/// Número de dano/cura que sobe e some (contorno branco, cor por tipo).
struct FloatingNumber: View {
    let item: FloatNumber
    var size: CGFloat
    @State private var up = false

    private var color: Color {
        switch item.kind {
        case .damage: Theme.attack
        case .heal: Theme.heal
        case .guard: Theme.defense
        case .buff: Theme.goldLight
        case .debuff: Theme.arcaneLight
        }
    }

    var body: some View {
        Text(item.text)
            .font(ArcanaFont.number(size, weight: .black))
            .foregroundStyle(color)
            .shadow(color: .white, radius: 0, x: 1, y: 1)
            .shadow(color: .white, radius: 0, x: -1, y: -1)
            .shadow(color: color.opacity(0.8), radius: 10)
            .shadow(color: .black.opacity(0.6), radius: 2, y: 3)
            .fixedSize()
            .scaleEffect(up ? 1 : 0.6)
            .offset(y: up ? -34 : 0)
            .opacity(up ? 1 : 0)
            .onAppear {
                withAnimation(.spring(duration: 0.35)) { up = true }
            }
    }
}

/// Dois cortes cruzados sobre a carta atingida.
struct SlashMark: View {
    @State private var drawn: CGFloat = 0

    var body: some View {
        ZStack {
            SlashLine(flip: false).trim(from: 0, to: drawn)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            SlashLine(flip: true).trim(from: 0, to: drawn)
                .stroke(Theme.attack, style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .shadow(color: Theme.attack.opacity(0.8), radius: 8)
        .padding(-6)
        .onAppear { withAnimation(.easeOut(duration: 0.16)) { drawn = 1 } }
    }
}

nonisolated struct SlashLine: Shape {
    var flip: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        if flip {
            p.move(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.2))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height * 0.15))
        } else {
            p.move(to: CGPoint(x: rect.minX + rect.width * 0.1, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.05, y: rect.maxY))
        }
        return p
    }
}

/// Escudo hexagonal azul quando a defesa segura o ataque.
struct HexShield: View {
    var body: some View {
        ZStack {
            Hexagon().fill(RadialGradient(colors: [Theme.defense.opacity(0.06), Theme.defense.opacity(0.45)], center: .center, startRadius: 4, endRadius: 50))
            Hexagon().stroke(Color(hex: 0xCFE4FF), lineWidth: 2)
            Icon(.shield, size: 22, color: Color(hex: 0xCFE4FF))
        }
        .shadow(color: Theme.defense.opacity(0.8), radius: 12)
        .padding(-14)
    }
}

nonisolated struct Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.75, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

/// Anel dourado que abre quando um monstro é invocado.
struct SummonRing: View {
    @State private var open = false
    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .strokeBorder(Theme.goldLight, lineWidth: 2)
            .shadow(color: Theme.gold, radius: 10)
            .scaleEffect(open ? 1.5 : 0.9)
            .opacity(open ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.55)) { open = true } }
    }
}

/// Círculo mágico roxo no centro da tela com a carta usada (B07).
struct SpellCircle: View {
    let card: Card
    @State private var turn = false
    @State private var show = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            ZStack {
                Circle().stroke(Theme.arcane, lineWidth: 2)
                Circle().stroke(Theme.arcaneLight.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 6])).padding(14)
                StarShape().stroke(Theme.arcane.opacity(0.7), lineWidth: 1.5).padding(26)
                Circle().stroke(Theme.arcane.opacity(0.5), lineWidth: 1).padding(52)
            }
            .frame(width: 240, height: 240)
            .rotationEffect(.degrees(turn ? 90 : 0))
            .shadow(color: Theme.arcane.opacity(0.8), radius: 20)
            VStack(spacing: 10) {
                CardView(card: card, width: 110)
                Text(card.name).font(ArcanaFont.serif(18)).foregroundStyle(Theme.arcaneLight)
            }
        }
        .scaleEffect(show ? 1 : 0.7)
        .opacity(show ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.3)) { show = true }
            withAnimation(.linear(duration: 0.9)) { turn = true }
        }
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

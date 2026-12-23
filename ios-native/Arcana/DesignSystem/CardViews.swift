import SwiftUI

/// Arte da carta: imagem enviada pelo jogador ou, sem imagem, a runa em kanji sobre a textura riscada.
struct CardArt: View {
    let card: Card
    var runeSize: CGFloat = 34
    var outlined = true

    var body: some View {
        ZStack {
            (card.isSpell ? Theme.artBgSpell : Theme.artBg)
            Hatch(step: runeSize > 60 ? 8 : 6).stroke(Color.white.opacity(0.06), lineWidth: 1)
            if let url = card.imageURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        FocusedImage(image: image, focus: card.focus)
                    } else {
                        rune
                    }
                }
            } else {
                rune
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder((card.isSpell ? Theme.arcane : Theme.gold).opacity(outlined ? 0.3 : 0), lineWidth: 1))
    }

    private var rune: some View {
        Text(card.rune)
            .font(ArcanaFont.serif(runeSize))
            .foregroundStyle(card.isSpell ? Color(hex: 0xE8DAFF) : Theme.goldLight)
    }
}

/// Imagem com a "parte a mostrar" da carta (image_focus), igual à Web:
/// cobre o quadro, o ponto (x%, y%) da imagem fica em (x%, y%) do quadro,
/// e amplia `zoom` vezes em torno desse ponto.
struct FocusedImage: View {
    let image: Image
    let focus: ImageFocus
    var body: some View {
        GeometryReader { box in
            let w = box.size.width, h = box.size.height
            let fx = min(max(focus.x, 0), 100) / 100, fy = min(max(focus.y, 0), 100) / 100
            ZStack(alignment: .topLeading) {
                Color.clear.frame(width: w, height: h)
                // Alinha o ponto (fx, fy) da imagem com o ponto (fx, fy) do quadro.
                image.resizable().scaledToFill()
                    .frame(minWidth: w, minHeight: h)
                    .alignmentGuide(.leading) { d in d.width * fx - w * fx }
                    .alignmentGuide(.top) { d in d.height * fy - h * fy }
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .scaleEffect(min(max(focus.zoom, 1), ImageFocus.maxZoom), anchor: UnitPoint(x: fx, y: fy))
            .clipped()
        }
    }
}

/// Moldura comum das cartas: borda de tinta, filete interno e cantoneiras.
struct CardFrame: ViewModifier {
    let spell: Bool
    var cornerLength: CGFloat = 8
    var highlighted = false

    func body(content: Content) -> some View {
        content
            .background(spell ? Theme.cardBgSpell : Theme.cardBg)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusCard)
                    .strokeBorder(highlighted ? Theme.goldLight : (spell ? Theme.cardInkSpell : Theme.cardInk), lineWidth: 2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder((spell ? Theme.arcane : Theme.gold).opacity(0.35), lineWidth: 1)
                    .padding(3)
            }
            .overlay {
                CornerMarks(length: cornerLength, inset: 3)
                    .stroke(spell ? Theme.arcaneLight : Theme.gold, lineWidth: 1.2)
            }
    }
}

/// Moldura da carta do campo (64 × 90): cantos de 5, filete interno, sem cantoneiras.
struct FieldFrame: ViewModifier {
    var highlighted = false
    func body(content: Content) -> some View {
        content
            .background(Theme.cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(highlighted ? Theme.gold : Theme.cardInk, lineWidth: highlighted ? 3 : 2))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.gold.opacity(0.33), lineWidth: 1).padding(2.5))
    }
}

extension View {
    func fieldFrame(highlighted: Bool = false) -> some View { modifier(FieldFrame(highlighted: highlighted)) }
    func cardFrame(spell: Bool, cornerLength: CGFloat = 8, highlighted: Bool = false) -> some View {
        modifier(CardFrame(spell: spell, cornerLength: cornerLength, highlighted: highlighted))
    }
}

/// Número de custo da carta. Magia usa mana: o quadro fica roxo (igual à Web).
struct CostBadge: View {
    let cost: Int
    var size: CGFloat = 20
    var mana = false
    var body: some View {
        Text("\(cost)")
            .font(ArcanaFont.number(size * 0.6, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(mana ? Theme.manaBg : Theme.costBg, in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(mana ? Theme.arcaneLight : Theme.costBorder, lineWidth: 1))
            .accessibilityLabel(mana ? "マナ \(cost)" : "コスト \(cost)")
    }
}

struct StatPair: View {
    let attack: Int
    let defense: Int
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 3) {
            Icon(.sword, size: size * 0.95, color: Theme.attack, lineWidth: 2.2)
            Text("\(attack)").foregroundStyle(Theme.attack)
            Color.clear.frame(width: size * 0.67, height: 1)
            Icon(.shield, size: size * 0.85, color: Theme.defense)
            Text("\(defense)").foregroundStyle(Theme.defense)
        }
        .font(ArcanaFont.number(size, weight: .bold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// Carta de mão e de lista. Tamanho base 110 × 156, escala pelo `width`.
struct CardView: View {
    let card: Card
    var width: CGFloat = 110
    var highlighted = false
    var dimmed = false

    private var s: CGFloat { width / 110 }

    var body: some View {
        VStack(spacing: 4 * s) {
            HStack {
                CostBadge(cost: card.cost, size: 20 * s, mana: card.paysWithMana)
                Spacer()
                Text(card.isMonster ? "\(card.tier ?? 0)族" : "魔法")
                    .font(ArcanaFont.serif(10 * s))
                    .tracking(1)
                    .foregroundStyle(card.isSpell ? Theme.arcaneLight : Theme.gold.opacity(0.8))
            }
            .frame(height: 20 * s)
            CardArt(card: card, runeSize: (card.isSpell ? 30 : 34) * s)
                .frame(height: (card.isSpell ? 58 : 66) * s)
            Text(card.name)
                .font(ArcanaFont.serif(11 * s))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if card.isMonster {
                StatPair(attack: card.attack ?? 0, defense: card.defense ?? 0, size: 12 * s)
                    .frame(maxWidth: .infinity)
                    .frame(height: 24 * s)
                    .background(Theme.statsBg, in: RoundedRectangle(cornerRadius: 2))
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.border, lineWidth: 1))
            } else {
                Text(card.effectDescription ?? "")
                    .font(ArcanaFont.sans(9 * s))
                    .lineSpacing(1.5 * s)
                    .foregroundStyle(Color(hex: 0xC9C0DD))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(6 * s)
        .frame(width: width, height: width * 156 / 110)
        .cardFrame(spell: card.isSpell, cornerLength: 8 * s, highlighted: highlighted)
        .saturation(dimmed ? 0.6 : 1).brightness(dimmed ? -0.06 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if card.isMonster {
            return "\(card.name)、コスト\(card.cost)、攻撃力\(card.attack ?? 0)、防御力\(card.defense ?? 0)"
        }
        return "\(card.name)、魔法、マナ\(card.cost)、\(card.effectDescription ?? "")"
    }
}

/// Carta no campo de batalha (64 × 90 no iPhone).
struct FieldCardView: View {
    let monster: FieldMonster
    var width: CGFloat = 64
    var targetable = false
    var selected = false

    private var s: CGFloat { width / 64 }

    var body: some View {
        VStack(spacing: 3 * s) {
            CardArt(card: monster.card, runeSize: 22 * s, outlined: false)
                .frame(height: 40 * s)
            Text("ATK \(monster.atk)")
                .font(ArcanaFont.number(11 * s, weight: .heavy))
                .foregroundStyle(monster.atk > monster.baseAtk ? Theme.goldLight : (monster.atk < monster.baseAtk ? Theme.muted : Color(hex: 0xF08A80)))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HPBar(value: monster.currentHp, max: monster.maxHp, height: 5 * s, track: Color(hex: 0x0F0E15))
            Text("\(monster.currentHp)")
                .font(ArcanaFont.number(10 * s, weight: .bold))
                .foregroundStyle(Color(hex: 0xBFE8D0))
        }
        .padding(4 * s)
        .frame(width: width, height: width * 90 / 64)
        .fieldFrame(highlighted: selected)
        .overlay {
            if targetable {
                RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.attack, lineWidth: 1.5)
            }
        }
        .opacity(monster.attacked ? 0.55 : 1)
        .offset(y: selected ? -8 : 0)
        .animation(.spring(duration: 0.3), value: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(monster.card.name)、攻撃力\(monster.atk)、HP\(monster.currentHp)\(monster.attacked ? "、攻撃済み" : "")")
    }
}

/// Pisca devagar o contorno de quem pode ser alvo.
struct PulseModifier: ViewModifier {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion ? 1 : (on ? 1 : 0.35))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { on = true }
            }
    }
}

/// Espaço vazio do campo (borda tracejada).
struct EmptySlot: View {
    var width: CGFloat = 64
    var body: some View {
        RoundedRectangle(cornerRadius: 5)
            .strokeBorder(Theme.border.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(width: width, height: width * 90 / 64)
    }
}

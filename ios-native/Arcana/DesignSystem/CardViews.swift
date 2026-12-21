import SwiftUI

/// Arte da carta: imagem enviada pelo jogador ou, sem imagem, a runa em kanji sobre a textura riscada.
struct CardArt: View {
    let card: Card
    var runeSize: CGFloat = 34

    var body: some View {
        ZStack {
            (card.isSpell ? Theme.artBgSpell : Theme.artBg)
            Hatch(step: runeSize > 60 ? 8 : 6).stroke(Color.white.opacity(0.06), lineWidth: 1)
            if let url = card.imageURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        rune
                    }
                }
            } else {
                rune
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 2))
        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder((card.isSpell ? Theme.arcane : Theme.gold).opacity(0.3), lineWidth: 1))
    }

    private var rune: some View {
        Text(card.rune)
            .font(ArcanaFont.serif(runeSize))
            .foregroundStyle(card.isSpell ? Color(hex: 0xE8DAFF) : Theme.goldLight)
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

extension View {
    func cardFrame(spell: Bool, cornerLength: CGFloat = 8, highlighted: Bool = false) -> some View {
        modifier(CardFrame(spell: spell, cornerLength: cornerLength, highlighted: highlighted))
    }
}

struct CostBadge: View {
    let cost: Int
    var size: CGFloat = 20
    var body: some View {
        Text("\(cost)")
            .font(ArcanaFont.number(size * 0.6, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.costBg, in: RoundedRectangle(cornerRadius: 3))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Theme.costBorder, lineWidth: 1))
    }
}

struct StatPair: View {
    let attack: Int
    let defense: Int
    var size: CGFloat = 12

    var body: some View {
        HStack(spacing: 3) {
            Icon(.sword, size: size * 1.15, color: Theme.attack, lineWidth: 2.2)
            Text("\(attack)").foregroundStyle(Theme.attack)
            Spacer(minLength: 4)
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
                CostBadge(cost: card.cost, size: 20 * s)
                Spacer()
                Text(card.isMonster ? "\(card.tier ?? 0)族" : "魔法")
                    .font(ArcanaFont.serif(9 * s))
                    .tracking(1)
                    .foregroundStyle(card.isSpell ? Theme.arcaneLight : Theme.gold.opacity(0.8))
            }
            CardArt(card: card, runeSize: 32 * s)
                .frame(height: (card.isSpell ? 58 : 64) * s)
            Text(card.name)
                .font(ArcanaFont.serif(10.5 * s))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if card.isMonster {
                StatPair(attack: card.attack ?? 0, defense: card.defense ?? 0, size: 11 * s)
                    .padding(.horizontal, 6 * s)
                    .frame(height: 22 * s)
                    .background(Theme.statsBg, in: RoundedRectangle(cornerRadius: 2))
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Theme.border, lineWidth: 1))
            } else {
                Text(card.effectDescription ?? "")
                    .font(ArcanaFont.sans(8 * s))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(6 * s)
        .frame(width: width, height: width * 156 / 110)
        .cardFrame(spell: card.isSpell, cornerLength: 8 * s, highlighted: highlighted)
        .opacity(dimmed ? 0.45 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if card.isMonster {
            return "\(card.name)、コスト\(card.cost)、攻撃力\(card.attack ?? 0)、防御力\(card.defense ?? 0)"
        }
        return "\(card.name)、魔法、コスト\(card.cost)、\(card.effectDescription ?? "")"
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
            CardArt(card: monster.card, runeSize: 24 * s)
                .frame(height: 38 * s)
            Text("ATK \(monster.atk)")
                .font(ArcanaFont.number(10 * s, weight: .heavy))
                .foregroundStyle(monster.atk > monster.baseAtk ? Theme.goldLight : (monster.atk < monster.baseAtk ? Theme.muted : Theme.attack))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HPBar(value: monster.currentHp, max: monster.maxHp, height: 4 * s)
            Text("\(monster.currentHp)")
                .font(ArcanaFont.number(9.5 * s, weight: .bold))
                .foregroundStyle(Theme.text)
        }
        .padding(5 * s)
        .frame(width: width, height: width * 90 / 64)
        .cardFrame(spell: false, cornerLength: 0, highlighted: selected)
        .overlay {
            if targetable {
                RoundedRectangle(cornerRadius: Theme.radiusCard)
                    .strokeBorder(Theme.attack, lineWidth: 2)
                    .modifier(PulseModifier())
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
        RoundedRectangle(cornerRadius: Theme.radiusCard)
            .strokeBorder(Theme.border.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .frame(width: width, height: width * 90 / 64)
    }
}

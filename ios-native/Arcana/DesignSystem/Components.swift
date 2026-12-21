import SwiftUI

// MARK: - Botões

enum ArcanaButtonKind { case primary, secondary, danger, ghost }

/// Botão do ARCANA: placa chapada, cantos de 4 pt, texto em mincho com espaçamento.
/// O primário tem a borda de baixo mais grossa, como um botão de jogo de tabuleiro.
struct ArcanaButtonStyle: ButtonStyle {
    var kind: ArcanaButtonKind = .primary
    var height: CGFloat = 54
    var fullWidth = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(ArcanaFont.serif(height < 40 ? 14 : 17))
            .tracking(1.5)
            .foregroundStyle(foreground)
            .padding(.horizontal, 18)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .frame(height: height)
            .background(background)
            .overlay(border)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusButton))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var foreground: Color {
        guard isEnabled else { return Theme.dim }
        switch kind {
        case .primary: return Theme.onGold
        case .secondary: return Theme.gold
        case .danger: return Theme.attack
        case .ghost: return Theme.text
        }
    }

    @ViewBuilder private var background: some View {
        if !isEnabled {
            Theme.surface2
        } else {
            switch kind {
            case .primary: Theme.gold
            case .ghost: Theme.surface2
            default: Color.clear
            }
        }
    }

    @ViewBuilder private var border: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radiusButton)
        if !isEnabled {
            shape.strokeBorder(Theme.border, lineWidth: 1)
        } else {
            switch kind {
            case .primary:
                ZStack(alignment: .bottom) {
                    shape.strokeBorder(Color(hex: 0xE8D9A0), lineWidth: 1)
                    Rectangle().fill(Color(hex: 0xE8D9A0)).frame(height: 3)
                }
            case .secondary: shape.strokeBorder(Theme.gold.opacity(0.67), lineWidth: 1)
            case .danger: shape.strokeBorder(Theme.attack.opacity(0.67), lineWidth: 1)
            case .ghost: EmptyView()
            }
        }
    }
}

extension ButtonStyle where Self == ArcanaButtonStyle {
    static var arcanaPrimary: ArcanaButtonStyle { ArcanaButtonStyle(kind: .primary) }
    static var arcanaSecondary: ArcanaButtonStyle { ArcanaButtonStyle(kind: .secondary) }
    static var arcanaDanger: ArcanaButtonStyle { ArcanaButtonStyle(kind: .danger) }
    static func arcana(_ kind: ArcanaButtonKind, height: CGFloat = 54, fullWidth: Bool = true) -> ArcanaButtonStyle {
        ArcanaButtonStyle(kind: kind, height: height, fullWidth: fullWidth)
    }
}

// MARK: - Painéis e molduras

/// Cantoneiras em L nos quatro cantos (usadas nas cartas e nos painéis principais).
nonisolated struct CornerMarks: Shape {
    var length: CGFloat = 12
    var inset: CGFloat = 5

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = rect.insetBy(dx: inset, dy: inset)
        let a = length
        p.move(to: CGPoint(x: r.minX, y: r.minY + a)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + a, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - a, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + a))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - a)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - a, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + a, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - a))
        return p
    }
}

/// Textura riscada da arte das cartas (como gravura).
nonisolated struct Hatch: Shape {
    var step: CGFloat = 6
    func path(in rect: CGRect) -> Path {
        var p = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            p.move(to: CGPoint(x: x, y: rect.maxY))
            p.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += step
        }
        return p
    }
}

struct PanelModifier: ViewModifier {
    var hero = false
    var padding: CGFloat = 16
    var fill: Color = Theme.surface

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: Theme.radiusPanel))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radiusPanel)
                    .strokeBorder(hero ? Theme.gold : Theme.borderSoft, lineWidth: hero ? 1.5 : 1)
            }
            .overlay {
                if hero { CornerMarks().stroke(Theme.gold.opacity(0.6), lineWidth: 1.2) }
            }
    }
}

extension View {
    func panel(hero: Bool = false, padding: CGFloat = 16, fill: Color = Theme.surface) -> some View {
        modifier(PanelModifier(hero: hero, padding: padding, fill: fill))
    }
}

// MARK: - Texto

/// Rótulo pequeno em dourado com espaçamento largo (メールアドレス, 使用するデッキ…).
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(ArcanaFont.sans(11, weight: .semibold))
            .tracking(2)
            .foregroundStyle(Theme.goldLabel)
    }
}

/// Título grande de tela, com "voltar" opcional em cima.
struct ScreenTitle: View {
    let title: String
    var subtitle: String?
    var backLabel: String?
    var onBack: (() -> Void)?
    var trailing: AnyView?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let backLabel, let onBack {
                Button(action: onBack) {
                    HStack(spacing: 2) {
                        Text("‹ " + backLabel).font(ArcanaFont.sans(17))
                    }
                    .foregroundStyle(Theme.gold)
                }
            }
            HStack(alignment: .center) {
                Text(title)
                    .font(ArcanaFont.serif(30))
                    .tracking(1)
                    .foregroundStyle(Theme.text)
                Spacer()
                trailing
            }
            if let subtitle {
                Text(subtitle).font(ArcanaFont.sans(14)).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Entrada

struct ArcanaTextField: View {
    let label: String
    @Binding var text: String
    var placeholder = ""
    var secure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(ArcanaFont.sans(13, weight: .semibold)).tracking(1).foregroundStyle(Theme.muted)
            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .textContentType(contentType)
            .font(ArcanaFont.sans(16))
            .foregroundStyle(Theme.text)
            .tint(Theme.gold)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Theme.input, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
            .overlay(RoundedRectangle(cornerRadius: Theme.radiusButton).strokeBorder(error == nil ? Theme.border : Theme.attack, lineWidth: 1))
            if let error {
                Text(error).font(ArcanaFont.sans(12)).foregroundStyle(Theme.attack)
            }
        }
    }
}

/// Segmentado com cantos retos (すべて / モンスター / 魔法, 弱 / 中 / 強).
struct ArcanaSegmented<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value
    var accent: Color = Theme.gold

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { value, label in
                let on = value == selection
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { selection = value }
                } label: {
                    Text(label)
                        .font(ArcanaFont.sans(14, weight: .semibold))
                        .foregroundStyle(on ? Theme.onGold : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(on ? accent : .clear, in: RoundedRectangle(cornerRadius: 5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .frame(height: 44)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.border, lineWidth: 1))
    }
}

struct Chip: View {
    let text: String
    var on: Bool
    var accent: Color = Theme.gold
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .font(ArcanaFont.sans(14, weight: .semibold))
                .foregroundStyle(on ? Theme.onGold : Theme.muted)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(on ? accent : Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusButton))
                .overlay(RoundedRectangle(cornerRadius: Theme.radiusButton).strokeBorder(on ? .clear : Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

enum BadgeKind { case ok, ng, neutral }

struct Badge: View {
    let text: String
    var kind: BadgeKind = .neutral
    init(_ text: String, kind: BadgeKind = .neutral) { self.text = text; self.kind = kind }

    var body: some View {
        let color: Color = switch kind { case .ok: Theme.heal; case .ng: Theme.attack; case .neutral: Theme.muted }
        Text(text)
            .font(ArcanaFont.sans(12, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 4))
    }
}

/// Barra de HP: verde, dourada abaixo de 50%, vermelha abaixo de 25%.
struct HPBar: View {
    let value: Int
    let max: Int
    var height: CGFloat = 6
    var track: Color = Theme.bg

    var body: some View {
        let ratio = max > 0 ? Swift.max(0, Swift.min(1, Double(value) / Double(max))) : 0
        let color: Color = ratio <= 0.25 ? Theme.attack : (ratio <= 0.5 ? Theme.gold : Theme.heal)
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle().fill(track)
                Rectangle().fill(color).frame(width: geo.size.width * ratio)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 1))
        .animation(.easeOut(duration: 0.4), value: value)
    }
}

/// Mensagem de erro dentro da tela (em vez de alerta do sistema).
struct ErrorBanner: View {
    let message: String
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle().fill(Theme.attack).frame(width: 3)
            Text(message).font(ArcanaFont.sans(13)).foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Theme.attack.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.radiusButton))
    }
}

struct LoadingView: View {
    var body: some View {
        ProgressView().tint(Theme.gold).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Avatar quadrado com uma runa (敵, ア, CPU).
struct Avatar: View {
    let label: String
    var enemy = false
    var size: CGFloat = 48

    var body: some View {
        Text(label)
            .font(label.count > 2 ? ArcanaFont.sans(size * 0.28, weight: .bold) : ArcanaFont.serif(size * 0.5))
            .foregroundStyle(enemy ? Color.white : Theme.onGold)
            .frame(width: size, height: size)
            .background(enemy ? Color(hex: 0xA2453D) : Theme.gold, in: Circle())
            .overlay(Circle().strokeBorder(enemy ? Theme.attack : Theme.goldLight, lineWidth: 2))
    }
}

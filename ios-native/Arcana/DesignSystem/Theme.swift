import SwiftUI

/// Cores, fontes e medidas do ARCANA. Mesmos valores do FigCraft (página Fundamentos)
/// e do docs/arcana/design/web-tokens.css usado na versão web.
enum Theme {
    // MARK: Cores
    static let bg = Color(hex: 0x0F0E15)
    static let bgDeep = Color(hex: 0x0B0A12)
    static let surface = Color(hex: 0x17152A)
    static let surface2 = Color(hex: 0x1E1A3A)
    static let input = Color(hex: 0x110F1A)
    static let border = Color(hex: 0x3A3060)
    static let borderSoft = Color(hex: 0x2A2540)

    static let gold = Color(hex: 0xC9B87A)
    static let goldLight = Color(hex: 0xF0DFA0)
    static let goldDark = Color(hex: 0x8E7A3E)
    static let goldLabel = Color(hex: 0xB3A473)
    static let arcane = Color(hex: 0x9A70E0)
    static let arcaneLight = Color(hex: 0xC9A8FF)
    static let attack = Color(hex: 0xD4736A)
    static let defense = Color(hex: 0x6A9FD4)
    static let heal = Color(hex: 0x5FBF8A)

    static let text = Color(hex: 0xE8E0D0)
    static let muted = Color(hex: 0x9A8FB0)
    static let dim = Color(hex: 0x6B6080)
    static let onGold = Color(hex: 0x1A1408)

    // Cartas
    static let cardBg = Color(hex: 0x1A1626)
    static let cardBgSpell = Color(hex: 0x1C1428)
    static let cardInk = Color(hex: 0x8E7A3E)
    static let cardInkSpell = Color(hex: 0x5E3F8E)
    static let artBg = Color(hex: 0x2A2140)
    static let artBgSpell = Color(hex: 0x2C1D48)
    static let costBg = Color(hex: 0x22344F)
    static let costBorder = Color(hex: 0x8FBCEB)
    /// Quadro do número das magias (mana).
    static let manaBg = Color(hex: 0x3A2560)
    static let statsBg = Color(hex: 0x0E0C15)

    /// Fundo da tela: só um degradê vertical bem fraco (regra: nada de brilho em fundos).
    static let pageBackground = LinearGradient(
        colors: [Color(hex: 0x13101F), Color(hex: 0x0C0B12)],
        startPoint: .top, endPoint: .bottom
    )

    // MARK: Raios (cantos retos: nada de pílula)
    static let radiusButton: CGFloat = 4
    static let radiusCard: CGFloat = 6
    static let radiusPanel: CGFloat = 8
}

// MARK: - Fontes

enum ArcanaFont {
    /// Hiragino Mincho: logo, títulos de tela e de painel, nomes de carta, runas.
    static func serif(_ size: CGFloat, bold: Bool = true) -> Font {
        .custom(bold ? "HiraMinProN-W6" : "HiraMinProN-W3", size: size)
    }
    /// Hiragino Sans: texto corrido e rótulos.
    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .bold, .heavy, .black: name = "HiraginoSans-W7"
        case .semibold: name = "HiraginoSans-W6"
        case .medium: name = "HiraginoSans-W5"
        case .light, .thin, .ultraLight: name = "HiraginoSans-W2"
        default: name = "HiraginoSans-W3"
        }
        return .custom(name, size: size)
    }
    /// Números de HP, ATK, dano: SF Pro Rounded.
    static func number(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

extension View {
    /// Fundo padrão de todas as telas.
    func arcanaBackground() -> some View {
        background(Theme.pageBackground.ignoresSafeArea())
    }
}

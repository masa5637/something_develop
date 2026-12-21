import SwiftUI

/// Ícones próprios do ARCANA (mesmos traços do arcana-icons.svg).
/// Regra do design: nada de símbolos genéricos (⚔ ◆ ✦ ☰) nem SF Symbols nas áreas de jogo.
nonisolated enum ArcanaIcon: String, CaseIterable {
    case home, battle, cards, deck, config, sword, shield, plus, back, close, check, chevron

    /// Caminho no formato SVG (só comandos absolutos M L H V C Z).
    fileprivate var path: String {
        switch self {
        case .home: "M3 10.5 L11 3.5 L19 10.5 M5.5 9 V19 H16.5 V9 M9.5 19 V13.5 H12.5 V19"
        case .battle: "M4 4 L15.5 15.5 M18 4 L6.5 15.5 M4 4 H8 M4 4 V8 M18 4 H14 M18 4 V8 M3 15.5 L6.5 19 M19 15.5 L15.5 19"
        case .cards: "M5 6 H14 V19.5 H5 Z M8 3.5 H17.5 V17"
        case .deck: "M3.5 7.5 L11 4 L18.5 7.5 L11 11 Z M3.5 11.5 L11 15 L18.5 11.5 M3.5 15.5 L11 19 L18.5 15.5"
        case .config: "M3.5 6.5 H18.5 M3.5 11 H18.5 M3.5 15.5 H18.5 M8 4.5 V8.5 M14.5 9 V13 M7 13.5 V17.5"
        case .sword: "M19.25 2.75 L8.25 13.75 M5.5 11 L11 16.5 M2.75 19.25 L6.95 15.05"
        case .shield: "M11 1.8 L19.25 5.1 C19.25 12.5 15.8 17.6 11 20.2 C6.2 17.6 2.75 12.5 2.75 5.1 Z"
        case .plus: "M11 4 V18 M4 11 H18"
        case .back: "M14 4 L7 11 L14 18"
        case .close: "M5 5 L17 17 M17 5 L5 17"
        case .check: "M4 11.5 L9 16.5 L18 6"
        case .chevron: "M8 4 L15 11 L8 18"
        }
    }

    /// O escudo é preenchido; os outros são traço.
    var isFilled: Bool { self == .shield }
}

nonisolated struct IconShape: Shape {
    let icon: ArcanaIcon

    func path(in rect: CGRect) -> Path {
        let raw = SVGPath.parse(icon.path)
        let scale = min(rect.width, rect.height) / 22
        let dx = rect.minX + (rect.width - 22 * scale) / 2
        let dy = rect.minY + (rect.height - 22 * scale) / 2
        return raw.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: dx, ty: dy))
    }
}

struct Icon: View {
    let icon: ArcanaIcon
    var size: CGFloat = 22
    var color: Color = Theme.gold
    var lineWidth: CGFloat = 1.6

    init(_ icon: ArcanaIcon, size: CGFloat = 22, color: Color = Theme.gold, lineWidth: CGFloat = 1.6) {
        self.icon = icon
        self.size = size
        self.color = color
        self.lineWidth = lineWidth
    }

    var body: some View {
        Group {
            if icon.isFilled {
                IconShape(icon: icon).fill(color)
            } else {
                IconShape(icon: icon)
                    .stroke(color, style: StrokeStyle(lineWidth: lineWidth * size / 22, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Leitor mínimo de caminho SVG (M, L, H, V, C, Z absolutos).
nonisolated enum SVGPath {
    static func parse(_ string: String) -> Path {
        var path = Path()
        var tokens = tokenize(string)[...]
        var current = CGPoint.zero
        var command: Character = "M"

        func number() -> CGFloat {
            guard let token = tokens.popFirst(), let value = Double(token) else { return 0 }
            return CGFloat(value)
        }

        while let token = tokens.first {
            if let letter = token.first, letter.isLetter {
                command = letter
                tokens.removeFirst()
                if command == "Z" { path.closeSubpath(); continue }
            }
            switch command {
            case "M":
                current = CGPoint(x: number(), y: number())
                path.move(to: current)
                command = "L"
            case "L":
                current = CGPoint(x: number(), y: number())
                path.addLine(to: current)
            case "H":
                current.x = number()
                path.addLine(to: current)
            case "V":
                current.y = number()
                path.addLine(to: current)
            case "C":
                let c1 = CGPoint(x: number(), y: number())
                let c2 = CGPoint(x: number(), y: number())
                current = CGPoint(x: number(), y: number())
                path.addCurve(to: current, control1: c1, control2: c2)
            default:
                tokens.removeFirst()
            }
        }
        return path
    }

    private static func tokenize(_ string: String) -> [String] {
        var result: [String] = []
        var buffer = ""
        for ch in string {
            if ch.isLetter {
                if !buffer.isEmpty { result.append(buffer); buffer = "" }
                result.append(String(ch))
            } else if ch == " " || ch == "," {
                if !buffer.isEmpty { result.append(buffer); buffer = "" }
            } else {
                buffer.append(ch)
            }
        }
        if !buffer.isEmpty { result.append(buffer) }
        return result
    }
}

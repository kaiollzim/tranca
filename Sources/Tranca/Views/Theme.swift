import SwiftUI

enum Theme {
    static let bg = Color(hex: 0x15161A)
    static let sidebar = Color(hex: 0x1B1C21)
    static let card = Color(hex: 0x1C1D23)
    static let field = Color(hex: 0x15161A)
    static let chip = Color(hex: 0x23242B)
    static let bubble = Color(hex: 0x2A2B33)
    static let stroke = Color.white.opacity(0.07)
    /// Borda de campos e botões de contorno.
    static let strokeStrong = Color.white.opacity(0.12)

    static let text = Color(hex: 0xF2F2F5)
    static let text1 = Color(hex: 0xE6E6EA)
    static let text2 = Color(hex: 0xC9C9D1)
    static let secondary = Color(hex: 0xA1A1AA)
    static let muted = Color(hex: 0x9696A0)
    static let faint = Color(hex: 0x6E6E78)

    static let brand = Color(hex: 0xB4A5FF)
    static let brandDeep = Color(hex: 0x8E7CF0)
    static let brandSoft = Color(hex: 0xE4DEFF)
    static let ink = Color(hex: 0x17151F)

    static let addiction = Color(hex: 0xFFB54D)
    static let addictionText = Color(hex: 0xFFC978)
    static let addictionSoft = Color(hex: 0xFFE1B0)
    static let distraction = Color(hex: 0x8FD3FF)
    static let distractionText = Color(hex: 0xA9DCFF)
    static let distractionInk = Color(hex: 0x0E1A24)
    static let good = Color(hex: 0x7EE0A8)
    static let coral = Color(hex: 0xFF8A7A)
    static let coralText = Color(hex: 0xFFB4A8)

    static func color(for kind: BlockKind) -> Color { kind == .addiction ? addiction : distraction }
    static func textColor(for kind: BlockKind) -> Color { kind == .addiction ? addictionText : distractionText }

    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.82)
    /// Apertar um botão: rápido e sem quique.
    static let press = Animation.spring(duration: 0.2, bounce: 0)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

extension Font {
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
}

/// Escala de espaço (múltiplos de 4). Dentro de um grupo: xs–m. Entre grupos: l–xl. Margem da tela: xxl.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

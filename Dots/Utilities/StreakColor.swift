import SwiftUI

/// Escala de colores según los días de racha actual de un hábito.
enum StreakColor {
    static let gray = Color(hex: 0xC7C7CC)

    /// Color para una racha de `streak` días.
    static func color(for streak: Int) -> Color {
        switch streak {
        case ..<1:       gray                    // 0 días
        case 1...6:      Color(hex: 0xFFC83D)    // amarillo
        case 7...29:     Color(hex: 0xFF8A00)    // naranja
        case 30...99:    Color(hex: 0xFF3B30)    // rojo
        case 100...364:  Color(hex: 0xFF2D78)    // rosa
        default:         Color(hex: 0xA445FF)    // morado (365+)
        }
    }

    /// Relleno de los dots completados. Con racha 0 se usan en negro.
    static func fillColor(for streak: Int) -> Color {
        streak > 0 ? color(for: streak) : .black
    }
}

extension Color {
    /// Color a partir de un hexadecimal RGB, ej. `Color(hex: 0xFF8A00)`.
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

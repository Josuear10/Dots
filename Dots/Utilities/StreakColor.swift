import SwiftUI

/// Niveles de color según los días de racha. Los colores de cada nivel
/// los define el tema (`Palette.streakHexes`).
enum StreakColor {
    static let grayHex: UInt32 = 0xC7C7CC
    static let gray = Color(hex: grayHex)

    /// Nivel 0…4 de la escala para una racha de `streak` días; `nil` si es 0.
    static func level(for streak: Int) -> Int? {
        switch streak {
        case ..<1:       nil
        case 1...6:      0    // clásico: amarillo
        case 7...29:     1    // naranja
        case 30...99:    2    // rojo
        case 100...364:  3    // rosa
        default:         4    // morado (365+)
        }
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

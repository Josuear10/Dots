import SwiftUI

/// Claves de los ajustes guardados en `UserDefaults` (vía `@AppStorage`).
enum SettingsKey {
    static let appearance = "settings.appearance"
    static let theme = "settings.theme"
    static let allowPastDays = "settings.allowPastDays"
}

// MARK: - Apariencia (claro / oscuro)

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let `default`: Appearance = .light

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "Sistema"
        case .light: "Claro"
        case .dark: "Oscuro"
        }
    }

    /// Estilo que se aplica a las ventanas de la app.
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}

// MARK: - Temas de color

enum Theme: String, CaseIterable, Identifiable {
    case classic, pink, ocean, sage, lavender, mono

    static let `default`: Theme = .classic

    var id: Self { self }

    var title: String {
        switch self {
        case .classic: "Clásico"
        case .pink: "Rosa"
        case .ocean: "Océano"
        case .sage: "Salvia"
        case .lavender: "Lavanda"
        case .mono: "Monocromo"
        }
    }

    func palette(for scheme: ColorScheme) -> Palette {
        let dark = scheme == .dark
        switch self {
        case .classic:
            return Palette(inkHex: dark ? 0xF2F2F2 : 0x111111,
                           backgroundHex: dark ? 0x0B0B0C : 0xFFFFFF,
                           streakHexes: [0xFFC83D, 0xFF8A00, 0xFF3B30, 0xFF2D78, 0xA445FF])
        case .pink:
            return Palette(inkHex: dark ? 0xFF8FB8 : 0xC2185B,
                           backgroundHex: dark ? 0x170D12 : 0xFFF7FA,
                           streakHexes: [0xFFB3CD, 0xFF8AB3, 0xF25C93, 0xD63A75, 0xA61E55])
        case .ocean:
            return Palette(inkHex: dark ? 0x8DB8FF : 0x1D5FBF,
                           backgroundHex: dark ? 0x0B1018 : 0xF6F9FF,
                           streakHexes: [0xA9D2FF, 0x74B3FF, 0x3D8EF0, 0x1D66D1, 0x123F8C])
        case .sage:
            return Palette(inkHex: dark ? 0x8FD1B0 : 0x2E6B4F,
                           backgroundHex: dark ? 0x0C1410 : 0xF6FAF7,
                           streakHexes: [0xB8E3C8, 0x86CFA4, 0x4FAE7E, 0x2E8A5E, 0x1B5E3F])
        case .lavender:
            return Palette(inkHex: dark ? 0xB9A4FF : 0x6A4BC4,
                           backgroundHex: dark ? 0x110E1A : 0xF9F7FF,
                           streakHexes: [0xD4C6FF, 0xB49CFF, 0x9070F0, 0x6E4BD8, 0x4B2C9E])
        case .mono:
            // Solo blanco, negro y grises: la racha se intensifica hacia el
            // negro (claro) o hacia el blanco (oscuro).
            return Palette(inkHex: dark ? 0xFFFFFF : 0x000000,
                           backgroundHex: dark ? 0x000000 : 0xFAFAFA,
                           streakHexes: dark
                               ? [0x8A8A8A, 0xA8A8A8, 0xC6C6C6, 0xE3E3E3, 0xFFFFFF]
                               : [0x9E9E9E, 0x7A7A7A, 0x575757, 0x2E2E2E, 0x000000],
                           // Más tenue que el primer nivel, para que la llama
                           // sin marcar hoy no destaque más que una racha activa.
                           inactiveHex: dark ? 0x3A3A3A : 0xD4D4D4)
        }
    }
}

/// Colores concretos de un tema en modo claro u oscuro.
struct Palette: Equatable {
    /// Trazos de los dots, botones y acentos.
    let inkHex: UInt32
    /// Fondo de las pantallas.
    let backgroundHex: UInt32
    /// Escala de la racha (5 niveles, de racha corta a muy larga).
    let streakHexes: [UInt32]
    /// Llama sin racha o sin marcar hoy.
    var inactiveHex: UInt32 = StreakColor.grayHex

    var ink: Color { Color(hex: inkHex) }
    var background: Color { Color(hex: backgroundHex) }
    var inactive: Color { Color(hex: inactiveHex) }
    /// Texto o iconos encima de un fondo `ink` (chips seleccionados).
    var onInk: Color { background }
    /// Relleno suave para campos y filas.
    var surface: Color { ink.opacity(0.06) }

    /// Color de la racha (la llama). Con racha 0, gris.
    func streakColor(for streak: Int) -> Color {
        guard let level = StreakColor.level(for: streak) else { return inactive }
        return Color(hex: streakHexes[level])
    }

    /// Relleno de los dots completados. Con racha 0 se usa el color del tema.
    func fillColor(for streak: Int) -> Color {
        Color(hex: fillHex(for: streak))
    }

    /// Hex del relleno de los dots completados (ver `fillColor(for:)`).
    func fillHex(for streak: Int) -> UInt32 {
        guard let level = StreakColor.level(for: streak) else { return inkHex }
        return streakHexes[level]
    }

    /// Color del check encima del dot relleno: oscuro o claro, el que más contraste.
    func checkmarkColor(for streak: Int) -> Color {
        Color(hex: Palette.contrastingHex(on: fillHex(for: streak)))
    }

    /// Negro suave o blanco, el que tenga más contraste (WCAG) sobre `hex`.
    static func contrastingHex(on hex: UInt32) -> UInt32 {
        let dark: UInt32 = 0x111111
        let light: UInt32 = 0xFFFFFF
        return contrastRatio(hex, dark) >= contrastRatio(hex, light) ? dark : light
    }

    /// Relación de contraste WCAG 2 entre dos colores (de 1 a 21).
    static func contrastRatio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = relativeLuminance(a), lb = relativeLuminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    static func relativeLuminance(_ hex: UInt32) -> Double {
        func channel(_ value: UInt32) -> Double {
            let c = Double(value & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(hex >> 16) + 0.7152 * channel(hex >> 8) + 0.0722 * channel(hex)
    }

    static let classicLight = Theme.classic.palette(for: .light)
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.classicLight
}

extension EnvironmentValues {
    /// Colores del tema elegido en Ajustes.
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

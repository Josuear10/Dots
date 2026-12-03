import Foundation
import SwiftUI
import Testing
@testable import Dots

// MARK: - Marcar días pasados

struct DayMarkingTests {
    let calendar = Calendar.current

    private func nov(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    @Test func porDefectoSoloHoyYAyer() {
        let today = nov(20)
        #expect(DayMarking.canToggle(nov(20), today: today, allowPastDays: false))
        #expect(DayMarking.canToggle(nov(19), today: today, allowPastDays: false))
        #expect(!DayMarking.canToggle(nov(18), today: today, allowPastDays: false))
        #expect(!DayMarking.canToggle(nov(1), today: today, allowPastDays: false))
    }

    @Test func ayerCuentaAunqueLaHoraSeaDistinta() {
        // Hoy 00:30, ayer 23:59: sigue siendo "ayer".
        let today = nov(20, hour: 0)
        #expect(DayMarking.canToggle(nov(19, hour: 23), today: today, allowPastDays: false))
        #expect(!DayMarking.canToggle(nov(18, hour: 23), today: today, allowPastDays: false))
    }

    @Test func conLaOpcionActivaCualquierDiaPasado() {
        let today = nov(20)
        #expect(DayMarking.canToggle(nov(18), today: today, allowPastDays: true))
        #expect(DayMarking.canToggle(nov(1), today: today, allowPastDays: true))
        let lastYear = calendar.date(byAdding: .year, value: -1, to: today)!
        #expect(DayMarking.canToggle(lastYear, today: today, allowPastDays: true))
    }

    @Test func nuncaDiasFuturos() {
        let today = nov(20)
        #expect(!DayMarking.canToggle(nov(21), today: today, allowPastDays: false))
        #expect(!DayMarking.canToggle(nov(21), today: today, allowPastDays: true))
    }

    @Test func cruzaElCambioDeMes() {
        let dec1 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 9))!
        #expect(DayMarking.canToggle(nov(30), today: dec1, allowPastDays: false))
        #expect(!DayMarking.canToggle(nov(29), today: dec1, allowPastDays: false))
    }
}

// MARK: - Ajustes y temas

struct ThemeTests {
    /// Luminancia relativa (WCAG) de un color hexadecimal sRGB.
    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ v: UInt32) -> Double {
            let c = Double(v) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel((hex >> 16) & 0xFF)
             + 0.7152 * channel((hex >> 8) & 0xFF)
             + 0.0722 * channel(hex & 0xFF)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (l1, l2) = (luminance(a), luminance(b))
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    @Test func valoresPorDefecto() {
        #expect(Appearance.default == .light)
        #expect(Theme.default == .classic)
        let defaults = UserDefaults(suiteName: "dots.tests.\(UUID().uuidString)")!
        #expect(defaults.bool(forKey: SettingsKey.allowPastDays) == false)
    }

    @Test func aparienciaAplicaElEstiloCorrecto() {
        #expect(Appearance.system.interfaceStyle == .unspecified)
        #expect(Appearance.light.interfaceStyle == .light)
        #expect(Appearance.dark.interfaceStyle == .dark)
    }

    @Test func losValoresGuardadosSonEstables() {
        // Si cambian, los usuarios perderían su elección guardada.
        #expect(Appearance.allCases.map(\.rawValue) == ["system", "light", "dark"])
        #expect(Theme.allCases.map(\.rawValue) == ["classic", "pink", "ocean", "sage", "lavender", "mono"])
        #expect(Theme(rawValue: "pink") == .pink)
    }

    @Test func clasicoClaroConservaLosColoresOriginales() {
        let palette = Theme.classic.palette(for: .light)
        #expect(palette.backgroundHex == 0xFFFFFF)
        #expect(palette.streakHexes == [0xFFC83D, 0xFF8A00, 0xFF3B30, 0xFF2D78, 0xA445FF])
    }

    @Test(arguments: Theme.allCases, [ColorScheme.light, .dark])
    func cadaTemaTieneCincoNivelesDeRacha(theme: Theme, scheme: ColorScheme) {
        #expect(theme.palette(for: scheme).streakHexes.count == 5)
    }

    @Test(arguments: Theme.allCases, [ColorScheme.light, .dark])
    func elColorDelTemaSeLeeSobreElFondo(theme: Theme, scheme: ColorScheme) {
        let palette = theme.palette(for: scheme)
        // WCAG AA para texto: 4.5:1 (chips, días de la semana, iconos).
        #expect(contrast(palette.inkHex, palette.backgroundHex) >= 4.5)
    }

    @Test(arguments: Theme.allCases)
    func modoOscuroTieneFondoOscuroYClaroFondoClaro(theme: Theme) {
        #expect(luminance(theme.palette(for: .dark).backgroundHex) < 0.02)
        #expect(luminance(theme.palette(for: .light).backgroundHex) > 0.85)
    }

    @Test func losTemasSonDistintos() {
        let inks = Theme.allCases.map { $0.palette(for: .light).inkHex }
        #expect(Set(inks).count == inks.count)
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func monocromoSoloUsaGrises(scheme: ColorScheme) {
        let palette = Theme.mono.palette(for: scheme)
        let hexes = [palette.inkHex, palette.backgroundHex, palette.inactiveHex] + palette.streakHexes
        for hex in hexes {
            let (r, g, b) = ((hex >> 16) & 0xFF, (hex >> 8) & 0xFF, hex & 0xFF)
            #expect(r == g && g == b, "\(String(hex, radix: 16)) no es gris")
        }
    }

    @Test(arguments: [ColorScheme.light, .dark])
    func monocromoLaRachaSeIntensificaYLaLlamaApagadaNoDestaca(scheme: ColorScheme) {
        let palette = Theme.mono.palette(for: scheme)
        let steps = palette.streakHexes.map { contrast($0, palette.backgroundHex) }
        #expect(steps == steps.sorted())
        #expect(contrast(palette.inactiveHex, palette.backgroundHex) < steps[0])
    }

    @Test func nivelesDeRacha() {
        #expect(StreakColor.level(for: 0) == nil)
        #expect(StreakColor.level(for: 1) == 0)
        #expect(StreakColor.level(for: 6) == 0)
        #expect(StreakColor.level(for: 7) == 1)
        #expect(StreakColor.level(for: 30) == 2)
        #expect(StreakColor.level(for: 100) == 3)
        #expect(StreakColor.level(for: 365) == 4)
    }

    @Test func rellenoConRachaCeroUsaElColorDelTema() {
        let palette = Theme.pink.palette(for: .light)
        #expect(palette.fillColor(for: 0) == palette.ink)
        #expect(palette.fillColor(for: 3) == Color(hex: palette.streakHexes[0]))
        #expect(palette.streakColor(for: 0) == StreakColor.gray)
    }
}

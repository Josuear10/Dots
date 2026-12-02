import Foundation
import SwiftUI
import Testing
@testable import Dots

/// Días de la semana con la numeración de `Calendar`.
private enum Weekday {
    static let sun = 1, mon = 2, tue = 3, wed = 4, thu = 5, fri = 6, sat = 7
}

// MARK: - Resumen del día

@MainActor
struct DailySummaryTests {
    let calendar = Calendar.current

    /// Día de diciembre de 2026 al mediodía (el 1 es martes).
    private func dec(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func habit(_ weekdays: Set<Int> = Habit.allWeekdays, done: [Int] = []) -> HabitSnapshot {
        HabitSnapshot(scheduledWeekdays: weekdays,
                      completedDays: Set(done.map { calendar.startOfDay(for: dec($0)) }))
    }

    @Test func fechaDeReferencia() {
        #expect(calendar.component(.weekday, from: dec(1)) == Weekday.tue)
    }

    @Test func cuentaSoloLosHabitosProgramadosEseDia() {
        let gym = habit(done: [1])
        let estudiar = habit([Weekday.sun, Weekday.tue, Weekday.thu, Weekday.sat])
        let lectura = habit([Weekday.mon, Weekday.wed])   // no toca el martes
        let summary = DailySummary([gym, estudiar, lectura], on: dec(1), calendar: calendar)
        #expect(summary == DailySummary(completed: 1, total: 2))
        #expect(summary.title == "1 de 2 completados")
        #expect(summary.hint == "Falta 1")
        #expect(summary.fraction == 0.5)
        #expect(!summary.isPerfect)
    }

    @Test func unDiaNoProgramadoPeroCompletadoTambienCuenta() {
        let lectura = habit([Weekday.mon], done: [1])   // el 1 es martes
        let summary = DailySummary([lectura], on: dec(1), calendar: calendar)
        #expect(summary == DailySummary(completed: 1, total: 1))
        #expect(summary.isPerfect)
        #expect(summary.hint == "¡Día perfecto!")
    }

    @Test func laHoraDelDiaNoImporta() {
        let gym = habit(done: [1])
        #expect(DailySummary([gym], on: dec(1, hour: 0), calendar: calendar).completed == 1)
        #expect(DailySummary([gym], on: dec(1, hour: 23), calendar: calendar).completed == 1)
    }

    @Test func diaSinHabitos() {
        let summary = DailySummary([], on: dec(1), calendar: calendar)
        #expect(summary.total == 0)
        #expect(summary.fraction == 0)
        #expect(!summary.isPerfect)
        #expect(summary.title == "Nada programado hoy")
        #expect(summary.hint == "Día libre")
    }

    @Test func variosPendientesEnPlural() {
        let summary = DailySummary(completed: 0, total: 3)
        #expect(summary.hint == "Faltan 3")
        #expect(summary.remaining == 3)
    }

    @Test func valoresFueraDeRangoSeAjustan() {
        #expect(DailySummary(completed: 5, total: 2) == DailySummary(completed: 2, total: 2))
        #expect(DailySummary(completed: -1, total: -4) == DailySummary(completed: 0, total: 0))
    }

    // MARK: Mapa del mes

    @Test func nivelDeCadaDia() {
        let today = dec(10)
        let gym = habit(done: [3, 4])
        let estudiar = habit(done: [4])
        let all = [gym, estudiar]
        func level(_ day: Int, _ habits: [HabitSnapshot] = all) -> DayLevel {
            DayLevel(DailySummary(habits, on: dec(day), calendar: calendar),
                     day: dec(day), today: today, calendar: calendar)
        }
        #expect(level(2) == .missed)
        #expect(level(3) == .partial)
        #expect(level(4) == .full)
        #expect(level(10) == .missed)        // hoy, aún sin marcar
        #expect(level(11) == .future)
        #expect(level(4, []) == .free)
    }
}

// MARK: - Textos

@MainActor
struct StreakTextTests {
    @Test func ceroInvitaAEmpezar() {
        #expect(StreakText.text(for: 0) == "Empieza hoy")
        #expect(StreakText.text(for: -2) == "Empieza hoy")
    }

    @Test func singularYPlural() {
        #expect(StreakText.text(for: 1) == "1 día de racha")
        #expect(StreakText.text(for: 12) == "12 días de racha")
    }
}

// MARK: - Idioma

@MainActor
struct AppLocaleTests {
    /// Martes 1 de diciembre de 2026, 20:00.
    private var date: Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 20))!
    }

    @Test func conservaLaRegionPeroUsaEspanol() {
        let locale = Locale.app(from: Locale(identifier: "en_US"))
        #expect(locale.language.languageCode == .spanish)
        #expect(locale.region == .unitedStates)
    }

    @Test func encabezadoEnEspanolAunqueElTelefonoEsteEnIngles() {
        let locale = Locale.app(from: Locale(identifier: "en_GT"))
        let title = date.headerTitle(locale: locale)
        #expect(title.hasPrefix("Martes"))
        #expect(title.contains("diciembre"))
        #expect(!title.contains("Tuesday"))
    }

    @Test func inicialesDeLaSemanaEnEspanol() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.firstWeekday = 2
        let spanish = calendar.localized(Locale(identifier: "es_ES"))
        #expect(spanish.firstWeekday == 2)   // no cambia el primer día
        #expect(spanish.veryShortStandaloneWeekdaySymbols.contains("X"))
        #expect(!spanish.shortStandaloneWeekdaySymbols.contains("Tue"))
    }

    @Test func tituloDelMesSoloConLaPrimeraEnMayuscula() {
        #expect("diciembre de 2026".capitalizedFirst(locale: Locale(identifier: "es_ES")) == "Diciembre de 2026")
        #expect("".capitalizedFirst() == "")
        let title = Period.month.title(for: date)
        #expect(title.hasPrefix("Diciembre"))
        #expect(!title.contains(" De "))
    }

    @Test func huecosAntesDelPrimerDia() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2   // lunes
        #expect(calendar.leadingBlanks(before: date) == 1)   // martes
        calendar.firstWeekday = 1   // domingo
        #expect(calendar.leadingBlanks(before: date) == 2)
    }
}

// MARK: - Contraste del check

@MainActor
struct CheckmarkContrastTests {
    @Test func checkOscuroSobreColoresClaros() {
        #expect(Palette.contrastingHex(on: 0xFFC83D) == 0x111111)   // amarillo
        #expect(Palette.contrastingHex(on: 0xFFFFFF) == 0x111111)
    }

    @Test func checkClaroSobreColoresOscuros() {
        #expect(Palette.contrastingHex(on: 0x123F8C) == 0xFFFFFF)   // azul océano
        #expect(Palette.contrastingHex(on: 0x111111) == 0xFFFFFF)
    }

    @Test func relacionDeContrasteConocida() {
        #expect(abs(Palette.contrastRatio(0x000000, 0xFFFFFF) - 21) < 0.01)
        #expect(abs(Palette.contrastRatio(0x777777, 0x777777) - 1) < 0.0001)
    }

    @Test func todosLosTemasTienenUnCheckLegible() {
        for theme in Theme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let palette = theme.palette(for: scheme)
                for streak in [0, 1, 10, 50, 150, 400] {
                    let fill = palette.fillHex(for: streak)
                    let check = Palette.contrastingHex(on: fill)
                    // 3:1 es el mínimo para iconos (WCAG 1.4.11).
                    #expect(Palette.contrastRatio(fill, check) >= 3, "\(theme) \(scheme) racha \(streak)")
                }
            }
        }
    }
}

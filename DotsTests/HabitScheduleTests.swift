import Foundation
import SwiftData
import Testing
@testable import Dots

/// Días de la semana con la numeración de `Calendar`.
private enum Weekday {
    static let sun = 1, mon = 2, tue = 3, wed = 4, thu = 5, fri = 6, sat = 7
}

@MainActor
struct HabitScheduleTests {
    let container: ModelContainer
    let context: ModelContext
    let calendar = Calendar.current

    init() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: Habit.self, Completion.self, configurations: config)
        context = container.mainContext
    }

    /// Día de noviembre de 2026 al mediodía (el 2 es lunes, el 1 es domingo).
    private func nov(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: 12))!
    }

    private func makeHabit(_ weekdays: Set<Int> = Habit.allWeekdays, completed: [Int]) -> Habit {
        let habit = Habit(name: "Test", weekdays: weekdays)
        context.insert(habit)
        for day in completed { habit.toggle(nov(day), in: context) }
        return habit
    }

    @Test func fechasDeReferencia() {
        #expect(calendar.component(.weekday, from: nov(2)) == Weekday.mon)
        #expect(calendar.component(.weekday, from: nov(1)) == Weekday.sun)
    }

    // MARK: Días programados

    @Test func porDefectoEsTodosLosDias() {
        let habit = Habit(name: "Gym")
        #expect(habit.isEveryDay)
        #expect(habit.scheduleMask == 127)
        #expect(habit.scheduledWeekdays == Habit.allWeekdays)
        #expect(habit.scheduleDescription == "Todos los días")
    }

    @Test func guardaYLeeLosDiasElegidos() {
        let habit = Habit(name: "Gym", weekdays: [Weekday.mon, Weekday.wed, Weekday.fri])
        #expect(habit.scheduledWeekdays == [Weekday.mon, Weekday.wed, Weekday.fri])
        #expect(!habit.isEveryDay)
        #expect(habit.isScheduled(on: nov(2)))   // lunes
        #expect(!habit.isScheduled(on: nov(3)))  // martes
        #expect(habit.isScheduled(on: nov(4)))   // miércoles
    }

    @Test func conjuntoVacioOInvalidoSeTrataComoTodosLosDias() {
        let empty = Habit(name: "A", weekdays: [])
        #expect(empty.isEveryDay)
        let invalid = Habit(name: "B", weekdays: [0, 8, -1])
        #expect(invalid.isEveryDay)
        let mixed = Habit(name: "C", weekdays: [Weekday.mon, 9])
        #expect(mixed.scheduledWeekdays == [Weekday.mon])
    }

    @Test func descripcionSoloIncluyeLosDiasElegidos() {
        let habit = Habit(name: "Gym", weekdays: [Weekday.mon, Weekday.fri])
        let symbols = calendar.localized().shortStandaloneWeekdaySymbols
        let parts = habit.scheduleDescription.components(separatedBy: ", ")
        #expect(Set(parts) == [symbols[Weekday.mon - 1], symbols[Weekday.fri - 1]])
    }

    @Test func ordenDeLaSemanaRespetaElPrimerDia() {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        #expect(cal.orderedWeekdays == [2, 3, 4, 5, 6, 7, 1])
        cal.firstWeekday = 1
        #expect(cal.orderedWeekdays == [1, 2, 3, 4, 5, 6, 7])
    }

    // MARK: Racha (todos los días: mismo comportamiento que antes)

    @Test func rachaDiariaSinCambios() {
        let habit = makeHabit(completed: [2, 3, 4])
        #expect(habit.currentStreak(asOf: nov(4)) == 3)
        #expect(habit.currentStreak(asOf: nov(5)) == 3)   // hoy aún sin marcar: sigue viva
        #expect(habit.currentStreak(asOf: nov(6)) == 0)   // se saltó el 5
    }

    @Test func sinDiasCompletadosLaRachaEsCero() {
        let habit = makeHabit([Weekday.mon], completed: [])
        #expect(habit.currentStreak(asOf: nov(10)) == 0)
        #expect(habit.bestStreak == 0)
    }

    // MARK: Racha con días programados

    @Test func soloLunesNoPierdeRachaEntreSemana() {
        let habit = makeHabit([Weekday.mon], completed: [2, 9])
        #expect(habit.currentStreak(asOf: nov(13)) == 2)  // viernes: mar–vie no rompen
        #expect(habit.currentStreak(asOf: nov(15)) == 2)  // domingo
    }

    @Test func diaProgramadoDeHoySinMarcarNoRompeLaRacha() {
        let habit = makeHabit([Weekday.mon], completed: [2, 9])
        #expect(habit.currentStreak(asOf: nov(16)) == 2)  // lunes 16, aún sin marcar
    }

    @Test func saltarseUnDiaProgramadoRompeLaRacha() {
        let habit = makeHabit([Weekday.mon], completed: [2, 9])
        #expect(habit.currentStreak(asOf: nov(17)) == 0)  // el lunes 16 no se hizo
    }

    @Test func lunesMiercolesViernes() {
        let habit = makeHabit([Weekday.mon, Weekday.wed, Weekday.fri], completed: [2, 4, 6, 9])
        #expect(habit.currentStreak(asOf: nov(10)) == 4)
        #expect(habit.currentStreak(asOf: nov(11)) == 4)  // miércoles de hoy, aún sin marcar
        #expect(habit.currentStreak(asOf: nov(12)) == 0)  // se saltó el miércoles 11
    }

    @Test func completarUnDiaNoProgramadoSumaALaRacha() {
        let habit = makeHabit([Weekday.mon], completed: [2, 4, 9])  // el 4 es miércoles
        #expect(habit.currentStreak(asOf: nov(10)) == 3)
    }

    @Test func soloDiasNoProgramadosCompletadosTambienCuentan() {
        let habit = makeHabit([Weekday.mon], completed: [3, 4])  // martes y miércoles
        #expect(habit.currentStreak(asOf: nov(5)) == 2)
        #expect(habit.currentStreak(asOf: nov(10)) == 0)        // lunes 9 no se hizo
    }

    // MARK: Mejor racha

    @Test func mejorRachaConDiasProgramados() {
        // Lunes 2, 9 y 16 seguidos; se salta el 23 y luego el 30.
        let habit = makeHabit([Weekday.mon], completed: [2, 9, 16, 30])
        #expect(habit.bestStreak == 3)
        #expect(habit.streakLengths[calendar.startOfDay(for: nov(30))] == 1)
    }

    @Test func mejorRachaDiariaSinCambios() {
        let habit = makeHabit(completed: [2, 3, 5, 6, 7])
        #expect(habit.bestStreak == 3)
    }

    // MARK: Se puede marcar cualquier día

    @Test func sePuedeMarcarUnDiaNoProgramado() {
        let habit = makeHabit([Weekday.mon], completed: [])
        let filled = habit.toggle(nov(3), in: context)  // martes
        #expect(filled)
        #expect(habit.isCompleted(on: nov(3)))
        #expect(!habit.isScheduled(on: nov(3)))
    }
}

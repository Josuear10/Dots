import Foundation
import SwiftData

/// Un hábito, por ejemplo "Ir al gym".
@Model
final class Habit {
    var name: String = ""
    var createdAt: Date = Date.now
    var order: Int = 0
    /// Días de la semana programados, como máscara de bits: el bit `weekday - 1`
    /// (1 = domingo … 7 = sábado, como `Calendar`). 127 = todos los días.
    /// Los hábitos que ya existían toman el valor por defecto (todos los días).
    var scheduleMask: Int = 127
    /// Recordatorio diario (en los días programados) a la hora indicada.
    var reminderEnabled: Bool = false
    var reminderHour: Int = 9
    var reminderMinute: Int = 0
    /// Identificador estable para las notificaciones de este hábito.
    var reminderID: String = UUID().uuidString

    @Relationship(deleteRule: .cascade, inverse: \Completion.habit)
    var completions: [Completion] = []

    init(name: String, order: Int = 0, weekdays: Set<Int> = Habit.allWeekdays) {
        self.name = name
        self.createdAt = .now
        self.order = order
        self.scheduledWeekdays = weekdays
    }
}

/// Un día en el que se cumplió el hábito (un "dot" relleno).
@Model
final class Completion {
    var day: Date = Date.now
    /// Nota opcional tipo diario para ese día.
    var note: String = ""
    var habit: Habit?

    init(day: Date) {
        self.day = Calendar.current.startOfDay(for: day)
    }
}

// MARK: - Lógica de rachas

extension Habit {
    private var calendar: Calendar { .current }

    /// Todos los días completados, normalizados al inicio del día.
    var completedDays: Set<Date> {
        Set(completions.map { calendar.startOfDay(for: $0.day) })
    }

    func isCompleted(on date: Date) -> Bool {
        completedDays.contains(calendar.startOfDay(for: date))
    }

    func completion(on date: Date) -> Completion? {
        let day = calendar.startOfDay(for: date)
        return completions.first { calendar.isDate($0.day, inSameDayAs: day) }
    }

    /// Marca o desmarca un día. Devuelve `true` si el día quedó marcado.
    @discardableResult
    func toggle(_ date: Date, in context: ModelContext) -> Bool {
        let day = calendar.startOfDay(for: date)
        if let existing = completion(on: day) {
            completions.removeAll { $0.persistentModelID == existing.persistentModelID }
            context.delete(existing)
            return false
        } else {
            let completion = Completion(day: day)
            context.insert(completion)
            completion.habit = self
            return true
        }
    }

    // MARK: Notas

    func note(on date: Date) -> String {
        completion(on: date)?.note ?? ""
    }

    /// Guarda la nota de un día marcado. Si el día no está marcado no hace nada.
    func setNote(_ text: String, on date: Date) {
        guard let completion = completion(on: date) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if completion.note != trimmed {
            completion.note = trimmed
        }
    }

    /// Días que tienen una nota escrita.
    var notedDays: Set<Date> {
        Set(completions.filter { !$0.note.isEmpty }.map { calendar.startOfDay(for: $0.day) })
    }

    // MARK: Días programados

    /// Todos los días de la semana (1 = domingo … 7 = sábado).
    static let allWeekdays: Set<Int> = Set(1...7)

    /// Días de la semana en los que el usuario planea hacer el hábito.
    /// Nunca está vacío: una máscara vacía o inválida se trata como "todos los días".
    var scheduledWeekdays: Set<Int> {
        get {
            let mask = scheduleMask & 127
            guard mask != 0 else { return Habit.allWeekdays }
            return Set((1...7).filter { mask & (1 << ($0 - 1)) != 0 })
        }
        set {
            let mask = newValue
                .filter { (1...7).contains($0) }
                .reduce(0) { $0 | (1 << ($1 - 1)) }
            scheduleMask = mask == 0 ? 127 : mask
        }
    }

    var isEveryDay: Bool { scheduledWeekdays.count == 7 }

    /// `true` si ese día de la semana está programado.
    func isScheduled(on date: Date) -> Bool {
        scheduledWeekdays.contains(calendar.component(.weekday, from: date))
    }

    /// Texto corto con los días programados, en el orden de la semana local (ej. "lun, mié, vie").
    var scheduleDescription: String {
        guard !isEveryDay else { return "Todos los días" }
        let symbols = calendar.localized().shortStandaloneWeekdaySymbols
        return calendar.orderedWeekdays
            .filter { scheduledWeekdays.contains($0) }
            .map { symbols[$0 - 1] }
            .joined(separator: ", ")
    }

    // MARK: Recordatorio

    /// Hora del recordatorio en español con el formato de 12/24 h del usuario (ej. "9:00 a.m.").
    var reminderTimeText: String {
        let date = calendar.date(from: DateComponents(hour: reminderHour, minute: reminderMinute)) ?? .now
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .app))
    }

    // MARK: Rachas
    //
    // Los días NO programados no rompen la racha. Si se completan igualmente,
    // cuentan como un día más de racha.

    /// Racha actual. Hoy, si aún no está marcado, no rompe la racha.
    var currentStreak: Int { currentStreak(asOf: .now) }

    func currentStreak(asOf now: Date) -> Int {
        let days = completedDays
        guard let earliest = days.min() else { return 0 }
        let today = calendar.startOfDay(for: now)
        var day = today
        var count = 0
        while day >= earliest {
            if days.contains(day) {
                count += 1
            } else if day != today && isScheduled(on: day) {
                break
            }
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    /// Para cada día completado, cuántos días lleva la racha hasta ese día.
    var streakLengths: [Date: Int] {
        var result: [Date: Int] = [:]
        var run = 0
        var previous: Date?
        for day in completedDays.sorted() {
            if let previous, onlyOffDays(between: previous, and: day) {
                run += 1
            } else {
                run = 1
            }
            result[day] = run
            previous = day
        }
        return result
    }

    /// `true` si todos los días estrictamente entre `start` y `end` son no programados.
    private func onlyOffDays(between start: Date, and end: Date) -> Bool {
        var day = calendar.date(byAdding: .day, value: 1, to: start)!
        var checked = 0
        while day < end {
            // En 7 días seguidos siempre hay al menos uno programado.
            if isScheduled(on: day) || checked >= 7 { return false }
            checked += 1
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return true
    }

    /// La racha más larga de la historia del hábito.
    var bestStreak: Int {
        streakLengths.values.max() ?? 0
    }
}

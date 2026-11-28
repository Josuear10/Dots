import Foundation
import SwiftData

/// Un hábito, por ejemplo "Ir al gym".
@Model
final class Habit {
    var name: String = ""
    var createdAt: Date = Date.now
    var order: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \Completion.habit)
    var completions: [Completion] = []

    init(name: String, order: Int = 0) {
        self.name = name
        self.createdAt = .now
        self.order = order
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

    // MARK: Rachas

    /// Racha actual. Si hoy aún no está marcado, la racha sigue viva desde ayer.
    var currentStreak: Int {
        let days = completedDays
        var day = calendar.startOfDay(for: .now)
        if !days.contains(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        var count = 0
        while days.contains(day) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    /// Para cada día completado, cuántos días seguidos lleva la racha hasta ese día.
    var streakLengths: [Date: Int] {
        var result: [Date: Int] = [:]
        var run = 0
        var previous: Date?
        for day in completedDays.sorted() {
            if let previous, calendar.dateComponents([.day], from: previous, to: day).day == 1 {
                run += 1
            } else {
                run = 1
            }
            result[day] = run
            previous = day
        }
        return result
    }

    /// La racha más larga de la historia del hábito.
    var bestStreak: Int {
        streakLengths.values.max() ?? 0
    }
}

import Foundation

/// Lo mínimo de un hábito para calcular resúmenes: qué días toca y qué días se cumplió.
/// Se calcula una vez por hábito para no recorrer sus `completions` en cada día.
struct HabitSnapshot: Equatable {
    /// Días de la semana programados (1 = domingo … 7 = sábado).
    let scheduledWeekdays: Set<Int>
    /// Días completados, normalizados al inicio del día.
    let completedDays: Set<Date>

    init(scheduledWeekdays: Set<Int>, completedDays: Set<Date>) {
        self.scheduledWeekdays = scheduledWeekdays
        self.completedDays = completedDays
    }

    init(_ habit: Habit) {
        self.init(scheduledWeekdays: habit.scheduledWeekdays, completedDays: habit.completedDays)
    }
}

/// Resumen de un día: cuántos hábitos tocaban y cuántos se cumplieron.
/// Un hábito cuenta si ese día estaba programado o si se completó igualmente.
struct DailySummary: Equatable {
    let completed: Int
    let total: Int

    init(completed: Int, total: Int) {
        self.total = max(0, total)
        self.completed = min(max(0, completed), self.total)
    }

    init(_ habits: [HabitSnapshot], on date: Date, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        var completed = 0
        var total = 0
        for habit in habits {
            let done = habit.completedDays.contains(day)
            guard done || habit.scheduledWeekdays.contains(weekday) else { continue }
            total += 1
            if done { completed += 1 }
        }
        self.init(completed: completed, total: total)
    }

    var remaining: Int { total - completed }

    /// Progreso entre 0 y 1. Un día sin hábitos cuenta como 0.
    var fraction: Double { total == 0 ? 0 : Double(completed) / Double(total) }

    var isPerfect: Bool { total > 0 && completed == total }

    /// Ej. "1 de 2 completados".
    var title: String {
        total == 0 ? "Nada programado hoy" : "\(completed) de \(total) completados"
    }

    /// Texto corto de apoyo a la derecha del título.
    var hint: String {
        if total == 0 { return "Día libre" }
        if isPerfect { return "¡Día perfecto!" }
        return remaining == 1 ? "Falta 1" : "Faltan \(remaining)"
    }
}

/// Cómo se pinta cada día en el mapa del mes.
enum DayLevel: Equatable {
    /// Día que aún no llega.
    case future
    /// Ningún hábito tocaba ese día.
    case free
    /// Tocaba algo y no se cumplió nada.
    case missed
    /// Se cumplió una parte.
    case partial
    /// Se cumplió todo.
    case full

    init(_ summary: DailySummary, day: Date, today: Date, calendar: Calendar = .current) {
        if calendar.startOfDay(for: day) > calendar.startOfDay(for: today) {
            self = .future
        } else if summary.total == 0 {
            self = .free
        } else if summary.isPerfect {
            self = .full
        } else if summary.completed > 0 {
            self = .partial
        } else {
            self = .missed
        }
    }
}

/// Texto de la racha en la tarjeta de un hábito.
enum StreakText {
    static func text(for streak: Int) -> String {
        switch streak {
        case ..<1: "Empieza hoy"
        case 1: "1 día de racha"
        default: "\(streak) días de racha"
        }
    }
}

extension Date {
    /// Fecha para el encabezado de inicio, ej. "Martes, 1 de diciembre".
    func headerTitle(locale: Locale = .app) -> String {
        formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
            .capitalizedFirst(locale: locale)
    }
}

extension String {
    /// Solo la primera letra en mayúscula (ej. "diciembre de 2026" → "Diciembre de 2026").
    /// `capitalized` pondría en mayúscula cada palabra ("Diciembre De 2026").
    func capitalizedFirst(locale: Locale = .app) -> String {
        prefix(1).uppercased(with: locale) + dropFirst()
    }
}

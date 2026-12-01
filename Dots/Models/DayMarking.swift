import Foundation

/// Qué días se pueden marcar o desmarcar.
enum DayMarking {
    /// Por defecto solo hoy y ayer. Con `allowPastDays`, cualquier día que no sea futuro.
    static func canToggle(_ day: Date, today: Date = .now, allowPastDays: Bool,
                          calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: day)
        let today = calendar.startOfDay(for: today)
        guard day <= today else { return false }
        if allowPastDays { return true }
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }
        return day >= yesterday
    }

    static let lockedHint = "Solo puedes marcar hoy y ayer. Actívalo en Ajustes › Marcar días pasados."
}

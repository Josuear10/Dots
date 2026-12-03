import SwiftUI
import SwiftData

/// Cuadrícula de dots de un hábito para una semana, un mes o un año.
struct DotsGrid: View {
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var palette
    let habit: Habit
    let period: Period
    var reference: Date = .now
    /// Se llama después de marcar/desmarcar un día (`true` si quedó marcado).
    var onToggle: ((Date, Bool) -> Void)? = nil
    /// Se llama al mantener presionado un día marcado (para ver/editar su nota).
    var onLongPress: ((Date) -> Void)? = nil
    /// Permite marcar cualquier día pasado (si no, solo hoy y ayer).
    var allowPastDays: Bool = false
    /// Se llama al tocar un día pasado bloqueado.
    var onLockedTap: (() -> Void)? = nil

    private let calendar = Calendar.current

    var body: some View {
        let interval = calendar.dateInterval(of: period.component, for: reference)
            ?? DateInterval(start: reference, duration: 86_400)
        let days = calendar.days(in: interval)
        // El color se calcula una sola vez con la racha actual del hábito.
        let info = DayInfo(done: habit.completedDays,
                           fillColor: palette.fillColor(for: habit.currentStreak),
                           notes: habit.notedDays,
                           schedule: habit.scheduledWeekdays,
                           today: calendar.startOfDay(for: .now))

        switch period {
        case .week, .month:
            calendarGrid(days: days, info: info)
        case .year:
            yearGrid(days: days, info: info)
        }
    }

    /// Datos precalculados para pintar cada dot.
    private struct DayInfo {
        let done: Set<Date>
        let fillColor: Color
        let notes: Set<Date>
        let schedule: Set<Int>
        let today: Date
    }

    // Semana y mes: cuadrícula de 7 columnas con iniciales de los días.
    private func calendarGrid(days: [Date], info: DayInfo) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let leading = days.first.map(calendar.leadingBlanks(before:)) ?? 0
        // Cada celda se identifica por su fecha (no por su posición): así, al
        // pasar de semana a mes, los días de la semana se deslizan a su lugar
        // en el mes y el resto aparece suavemente, en vez de cambiar de golpe.
        let cells: [GridCell] = (0..<leading).map { .blank($0) } + days.map { .day($0) }
        let dotSize: CGFloat = period == .week ? 24 : 18

        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(calendar.orderedWeekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ForEach(cells) { cell in
                Group {
                    switch cell {
                    case .day(let day):
                        dot(for: day, info: info, size: dotSize)
                    case .blank:
                        Color.clear.frame(height: dotSize)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
    }

    /// Celda de la cuadrícula: un día o un hueco antes del primer día.
    private enum GridCell: Identifiable {
        case blank(Int)
        case day(Date)

        var id: String {
            switch self {
            case .blank(let index): "blank-\(index)"
            case .day(let date): "day-\(date.timeIntervalSinceReferenceDate)"
            }
        }
    }

    // Año: todos los días como puntos pequeños.
    private func yearGrid(days: [Date], info: DayInfo) -> some View {
        let columns = [GridItem(.adaptive(minimum: 14, maximum: 18), spacing: 2)]
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(days, id: \.self) { day in
                dot(for: day, info: info, size: 9)
            }
        }
    }

    private func dot(for day: Date, info: DayInfo, size: CGFloat) -> some View {
        DotButton(
            filled: info.done.contains(day),
            size: size,
            isFuture: day > info.today,
            isToday: day == info.today,
            isOffDay: !info.schedule.contains(calendar.component(.weekday, from: day)),
            isLocked: !DayMarking.canToggle(day, today: info.today, allowPastDays: allowPastDays,
                                            calendar: calendar),
            fillColor: info.fillColor,
            showsNoteIndicator: true,
            hasNote: info.notes.contains(day),
            onLongPress: onLongPress.map { callback in { callback(day) } },
            onLockedTap: onLockedTap
        ) {
            let filled = habit.toggle(day, in: context)
            ReminderScheduler.shared.refresh(habit)
            onToggle?(day, filled)
        }
    }
}

import Foundation
import SwiftData

/// Lógica para eliminar hábitos, separada de la vista para poder probarla.
enum HabitDeletion {
    /// Elimina el hábito (y en cascada sus días completados y notas) y
    /// reacomoda el `order` de los hábitos restantes para que quede 0, 1, 2…
    /// sin huecos. Así el siguiente hábito nuevo (`order = habits.count`)
    /// nunca repite un valor existente.
    ///
    /// - Parameters:
    ///   - habit: Hábito a eliminar.
    ///   - habits: Lista actual de hábitos (puede incluir al que se elimina).
    ///   - context: Contexto de SwiftData.
    ///   - reminders: Se cancelan los recordatorios del hábito.
    static func delete(_ habit: Habit, from habits: [Habit], in context: ModelContext,
                       reminders: ReminderScheduler = .shared) {
        reminders.cancel(reminderID: habit.reminderID)
        let targetID = habit.persistentModelID
        let remaining = habits
            .filter { $0.persistentModelID != targetID }
            .sorted { $0.order < $1.order }

        context.delete(habit)

        for (index, item) in remaining.enumerated() where item.order != index {
            item.order = index
        }
        try? context.save()
    }
}

/// Estado de la confirmación de borrado: qué hábito se pidió eliminar.
/// Se mantiene fuera de la vista para poder probar el flujo pedir → confirmar/cancelar.
struct DeleteRequest {
    private(set) var pending: Habit?

    var isPresented: Bool { pending != nil }

    /// El usuario tocó el icono de basura: se guarda el hábito y se muestra la confirmación.
    mutating func request(_ habit: Habit) {
        pending = habit
    }

    /// El usuario canceló: no se elimina nada.
    mutating func cancel() {
        pending = nil
    }

    /// El usuario confirmó: se elimina el hábito pendiente (si lo hay).
    mutating func confirm(habits: [Habit], in context: ModelContext,
                          reminders: ReminderScheduler = .shared) {
        guard let habit = pending else { return }
        pending = nil
        HabitDeletion.delete(habit, from: habits, in: context, reminders: reminders)
    }
}

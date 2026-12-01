import Foundation
import UserNotifications

/// Lo mínimo que necesitamos del centro de notificaciones (para poder probarlo).
protocol NotificationCenterClient: AnyObject {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: NotificationCenterClient {}

/// Programa y cancela los recordatorios de los hábitos.
struct ReminderScheduler {
    var center: NotificationCenterClient = UNUserNotificationCenter.current()

    static let shared = ReminderScheduler()

    // MARK: Plan (lógica pura)

    /// Un aviso a programar: su identificador y cuándo se repite.
    struct Slot: Equatable {
        let identifier: String
        let components: DateComponents
    }

    /// Avisos necesarios para un hábito. Si es de todos los días basta uno diario;
    /// si no, uno semanal por cada día programado.
    static func slots(for habit: Habit) -> [Slot] {
        guard habit.reminderEnabled else { return [] }
        let time = DateComponents(hour: habit.reminderHour, minute: habit.reminderMinute)
        if habit.isEveryDay {
            return [Slot(identifier: "\(habit.reminderID)-daily", components: time)]
        }
        return habit.scheduledWeekdays.sorted().map { weekday in
            var components = time
            components.weekday = weekday
            return Slot(identifier: "\(habit.reminderID)-\(weekday)", components: components)
        }
    }

    /// Todos los identificadores que un hábito podría haber usado.
    static func allIdentifiers(for reminderID: String) -> [String] {
        ["\(reminderID)-daily"] + (1...7).map { "\(reminderID)-\($0)" }
    }

    // MARK: Acciones

    /// Pide permiso para notificaciones. Devuelve `true` si se concedió.
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Reemplaza los recordatorios del hábito por los actuales.
    func schedule(_ habit: Habit) async {
        cancel(reminderID: habit.reminderID)
        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = "Es momento de completar tu hábito."
        content.sound = .default

        for slot in Self.slots(for: habit) {
            let trigger = UNCalendarNotificationTrigger(dateMatching: slot.components, repeats: true)
            let request = UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// Cancela todos los recordatorios de un hábito.
    func cancel(reminderID: String) {
        let ids = Self.allIdentifiers(for: reminderID)
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }
}

/// Muestra los recordatorios también cuando la app está abierta.
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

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

    /// Días hacia adelante que se programan. Los avisos no se repiten solos porque
    /// el texto depende de la racha de ese día; se reprograman al abrir la app y
    /// al marcar/desmarcar. 7 días por hábito deja margen bajo el límite de 64
    /// notificaciones pendientes de iOS.
    static let horizonDays = 7

    /// Un aviso a programar: su identificador, cuándo sale y qué dice.
    struct Slot: Equatable {
        let identifier: String
        let components: DateComponents
        let body: String
    }

    /// Avisos de los próximos días programados del hábito. Si hoy ya está
    /// completado o ya pasó la hora, hoy no se avisa.
    static func slots(for habit: Habit, now: Date = .now,
                      calendar: Calendar = .current) -> [Slot] {
        guard habit.reminderEnabled else { return [] }
        let today = calendar.startOfDay(for: now)
        return (0..<horizonDays).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  habit.isScheduled(on: day),
                  let fire = calendar.date(bySettingHour: habit.reminderHour,
                                           minute: habit.reminderMinute, second: 0, of: day),
                  fire > now,
                  !(offset == 0 && habit.isCompleted(on: day)) else { return nil }
            // Racha que tendría ese día si no marca nada antes: si se salta un
            // día programado intermedio, la racha ya es 0 y el aviso es el normal.
            let streak = habit.currentStreak(asOf: day)
            return Slot(identifier: "\(habit.reminderID)-d\(offset)",
                        components: calendar.dateComponents([.year, .month, .day, .hour, .minute],
                                                            from: fire),
                        body: body(streak: streak))
        }
    }

    /// Texto del aviso: normal si no hay racha; si la hay, que no la pierda.
    static func body(streak: Int) -> String {
        guard streak > 0 else { return "Es momento de completar tu hábito." }
        return "No pierdas tu racha de \(streak) \(streak == 1 ? "día" : "días")."
    }

    /// Todos los identificadores que un hábito podría haber usado
    /// (incluye los de los avisos repetidos de versiones anteriores).
    static func allIdentifiers(for reminderID: String) -> [String] {
        ["\(reminderID)-daily"]
            + (1...7).map { "\(reminderID)-\($0)" }
            + (0..<horizonDays).map { "\(reminderID)-d\($0)" }
    }

    // MARK: Acciones

    /// Pide permiso para notificaciones. Devuelve `true` si se concedió.
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Reemplaza los recordatorios del hábito por los actuales.
    func schedule(_ habit: Habit, now: Date = .now) async {
        cancel(reminderID: habit.reminderID)
        for slot in Self.slots(for: habit, now: now) {
            let content = UNMutableNotificationContent()
            content.title = habit.name
            content.body = slot.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: slot.components, repeats: false)
            let request = UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// Reprograma en segundo plano si el hábito tiene recordatorio
    /// (al marcar/desmarcar un día cambia la racha y, con ella, el texto).
    @MainActor
    func refresh(_ habit: Habit) {
        guard habit.reminderEnabled else { return }
        Task { await schedule(habit) }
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

import SwiftUI
import SwiftData
import UserNotifications

@main
struct DotsApp: App {
    init() {
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()   // Aplica la apariencia y el tema elegidos en Ajustes
        }
        .modelContainer(for: [Habit.self, Completion.self])
    }
}

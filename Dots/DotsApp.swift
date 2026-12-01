import SwiftUI
import SwiftData

@main
struct DotsApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.light)   // App siempre en blanco
                .tint(.black)                   // Detalles en negro
        }
        .modelContainer(for: [Habit.self, Completion.self])
    }
}

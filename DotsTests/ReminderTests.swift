import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Dots

/// Centro de notificaciones falso que guarda lo que se le pide.
final class FakeNotificationCenter: NotificationCenterClient {
    var grantAuthorization = true
    var added: [UNNotificationRequest] = []
    var removedPending: [String] = []
    var removedDelivered: [String] = []

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        grantAuthorization
    }

    func add(_ request: UNNotificationRequest) async throws {
        added.removeAll { $0.identifier == request.identifier }
        added.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedPending += identifiers
        added.removeAll { identifiers.contains($0.identifier) }
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedDelivered += identifiers
    }
}

@MainActor
struct ReminderTests {
    let container: ModelContainer
    let context: ModelContext
    let center = FakeNotificationCenter()
    var scheduler: ReminderScheduler { ReminderScheduler(center: center) }

    init() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: Habit.self, Completion.self, configurations: config)
        context = container.mainContext
    }

    private func makeHabit(_ name: String = "Gym", weekdays: Set<Int> = Habit.allWeekdays,
                           reminder: (Int, Int)? = (7, 30)) -> Habit {
        let habit = Habit(name: name, weekdays: weekdays)
        if let reminder {
            habit.reminderEnabled = true
            habit.reminderHour = reminder.0
            habit.reminderMinute = reminder.1
        }
        context.insert(habit)
        return habit
    }

    // MARK: Modelo

    @Test func porDefectoNoHayRecordatorio() {
        let habit = Habit(name: "Leer")
        #expect(!habit.reminderEnabled)
        #expect(!habit.reminderID.isEmpty)
        #expect(Habit(name: "Otro").reminderID != habit.reminderID)
    }

    @Test func textoDeLaHoraUsaElFormatoLocalEnEspanol() {
        let habit = makeHabit(reminder: (7, 30))
        let expected = Calendar.current.date(from: DateComponents(hour: 7, minute: 30))!
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .app))
        #expect(habit.reminderTimeText == expected)
    }

    // MARK: Plan de avisos

    @Test func sinRecordatorioNoHayAvisos() {
        let habit = makeHabit(reminder: nil)
        #expect(ReminderScheduler.slots(for: habit).isEmpty)
    }

    @Test func todosLosDiasUsaUnSoloAvisoDiario() {
        let habit = makeHabit(reminder: (7, 30))
        let slots = ReminderScheduler.slots(for: habit)
        #expect(slots.count == 1)
        #expect(slots[0].identifier == "\(habit.reminderID)-daily")
        #expect(slots[0].components == DateComponents(hour: 7, minute: 30))
    }

    @Test func soloLosDiasProgramadosTienenAviso() {
        let habit = makeHabit(weekdays: [2, 4, 6], reminder: (20, 0))  // lun, mié, vie
        let slots = ReminderScheduler.slots(for: habit)
        #expect(slots.map(\.components.weekday) == [2, 4, 6])
        #expect(slots.allSatisfy { $0.components.hour == 20 && $0.components.minute == 0 })
        #expect(slots.map(\.identifier) == [2, 4, 6].map { "\(habit.reminderID)-\($0)" })
    }

    // MARK: Programar y cancelar

    @Test func programaLasNotificacionesRepetidas() async {
        let habit = makeHabit(weekdays: [2, 6], reminder: (8, 15))
        await scheduler.schedule(habit)

        #expect(center.added.count == 2)
        for request in center.added {
            #expect(request.content.title == "Gym")
            let trigger = request.trigger as? UNCalendarNotificationTrigger
            #expect(trigger?.repeats == true)
            #expect(trigger?.dateComponents.hour == 8)
            #expect(trigger?.dateComponents.minute == 15)
        }
    }

    @Test func reprogramarReemplazaLosAvisosAnteriores() async {
        let habit = makeHabit(reminder: (8, 0))
        await scheduler.schedule(habit)
        habit.scheduledWeekdays = [2]
        await scheduler.schedule(habit)

        #expect(center.added.map(\.identifier) == ["\(habit.reminderID)-2"])
    }

    @Test func sinRecordatorioNoProgramaNada() async {
        let habit = makeHabit(reminder: nil)
        await scheduler.schedule(habit)
        #expect(center.added.isEmpty)
    }

    @Test func cancelarQuitaTodosLosIdentificadoresPosibles() {
        scheduler.cancel(reminderID: "abc")
        let expected = ["abc-daily"] + (1...7).map { "abc-\($0)" }
        #expect(center.removedPending == expected)
        #expect(center.removedDelivered == expected)
    }

    @Test func permisoConcedidoYNegado() async {
        #expect(await scheduler.requestAuthorization())
        center.grantAuthorization = false
        #expect(await !scheduler.requestAuthorization())
    }

    // MARK: Al eliminar

    @Test func eliminarElHabitoCancelaSusRecordatorios() async throws {
        let gym = makeHabit("Gym", reminder: (7, 0))
        let leer = makeHabit("Leer", reminder: (21, 0))
        await scheduler.schedule(gym)
        await scheduler.schedule(leer)

        HabitDeletion.delete(gym, from: [gym, leer], in: context, reminders: scheduler)

        #expect(center.added.map(\.content.title) == ["Leer"])
    }
}

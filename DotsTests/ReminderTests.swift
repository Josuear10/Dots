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

    private let calendar = Calendar.current

    /// Miércoles 2 de diciembre de 2026, 10:00.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 10))!
    }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    private func complete(_ habit: Habit, offsets: [Int]) {
        offsets.forEach { habit.toggle(day($0), in: context) }
    }

    @Test func sinRecordatorioNoHayAvisos() {
        let habit = makeHabit(reminder: nil)
        #expect(ReminderScheduler.slots(for: habit, now: now).isEmpty)
    }

    @Test func todosLosDiasProgramaLosProximosSieteDias() {
        let habit = makeHabit(reminder: (20, 0))
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots.map(\.identifier) == (0..<7).map { "\(habit.reminderID)-d\($0)" })
        #expect(slots.map(\.components.day) == (0..<7).map { calendar.component(.day, from: day($0)) })
        #expect(slots.allSatisfy { $0.components.hour == 20 && $0.components.minute == 0 })
    }

    @Test func siYaPasoLaHoraHoyNoSeAvisa() {
        let habit = makeHabit(reminder: (8, 0))
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots.count == 6)
        #expect(slots.first?.components.day == calendar.component(.day, from: day(1)))
    }

    @Test func hoyCompletadoNoSeAvisaHoy() {
        let habit = makeHabit(reminder: (20, 0))
        complete(habit, offsets: [0])
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(!slots.map(\.identifier).contains("\(habit.reminderID)-d0"))
    }

    @Test func soloLosDiasProgramadosTienenAviso() {
        let habit = makeHabit(weekdays: [2, 4, 6], reminder: (20, 0))  // lun, mié, vie
        let slots = ReminderScheduler.slots(for: habit, now: now)
        let weekdays = slots.map { calendar.component(.weekday, from: calendar.date(from: $0.components)!) }
        #expect(slots.count == 3)
        #expect(weekdays.allSatisfy { [2, 4, 6].contains($0) })
    }

    // MARK: Texto según la racha

    @Test func sinRachaUsaElMensajeNormal() {
        let habit = makeHabit(reminder: (20, 0))
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots.allSatisfy { $0.body == "Es momento de completar tu hábito." })
    }

    @Test func conRachaRecuerdaNoPerderla() {
        let habit = makeHabit(reminder: (20, 0))
        complete(habit, offsets: [-3, -2, -1])
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots[0].body == "No pierdas tu racha de 3 días.")
        // Si hoy no marca, mañana ya no hay racha que cuidar.
        #expect(slots[1].body == "Es momento de completar tu hábito.")
    }

    @Test func alCompletarHoyElAvisoDeMananaSumaElDia() {
        let habit = makeHabit(reminder: (20, 0))
        complete(habit, offsets: [-3, -2, -1, 0])
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots.first?.identifier == "\(habit.reminderID)-d1")
        #expect(slots.first?.body == "No pierdas tu racha de 4 días.")
    }

    @Test func losDiasNoProgramadosNoRompenLaRacha() {
        // Lun, mié, vie. Hoy es miércoles; el lunes se completó.
        let habit = makeHabit(weekdays: [2, 4, 6], reminder: (20, 0))
        complete(habit, offsets: [-2])
        let slots = ReminderScheduler.slots(for: habit, now: now)
        #expect(slots.first?.body == "No pierdas tu racha de 1 día.")
    }

    @Test func singularYPlural() {
        #expect(ReminderScheduler.body(streak: 0) == "Es momento de completar tu hábito.")
        #expect(ReminderScheduler.body(streak: 1) == "No pierdas tu racha de 1 día.")
        #expect(ReminderScheduler.body(streak: 12) == "No pierdas tu racha de 12 días.")
    }

    // MARK: Programar y cancelar

    @Test func programaAvisosConElNombreYElTextoDeCadaDia() async {
        let habit = makeHabit(reminder: (20, 0))
        complete(habit, offsets: [-1])
        await scheduler.schedule(habit, now: now)

        #expect(center.added.count == 7)
        #expect(center.added.allSatisfy { $0.content.title == "Gym" })
        #expect(center.added.allSatisfy { ($0.trigger as? UNCalendarNotificationTrigger)?.repeats == false })
        #expect(center.added.first?.content.body == "No pierdas tu racha de 1 día.")
    }

    @Test func reprogramarReemplazaLosAvisosAnteriores() async {
        let habit = makeHabit(reminder: (20, 0))
        await scheduler.schedule(habit, now: now)
        habit.scheduledWeekdays = [5]  // jueves = mañana
        await scheduler.schedule(habit, now: now)

        #expect(center.added.map(\.identifier) == ["\(habit.reminderID)-d1"])
    }

    @Test func sinRecordatorioNoProgramaNada() async {
        let habit = makeHabit(reminder: nil)
        await scheduler.schedule(habit, now: now)
        #expect(center.added.isEmpty)
    }

    @Test func cancelarQuitaTodosLosIdentificadoresPosibles() {
        scheduler.cancel(reminderID: "abc")
        let expected = ["abc-daily"] + (1...7).map { "abc-\($0)" } + (0..<7).map { "abc-d\($0)" }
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
        await scheduler.schedule(gym, now: now)
        await scheduler.schedule(leer, now: now)

        HabitDeletion.delete(gym, from: [gym, leer], in: context, reminders: scheduler)

        #expect(!center.added.isEmpty)
        #expect(Set(center.added.map(\.content.title)) == ["Leer"])
    }
}

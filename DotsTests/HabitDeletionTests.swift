import Foundation
import SwiftData
import Testing
@testable import Dots

@MainActor
struct HabitDeletionTests {
    let container: ModelContainer
    let context: ModelContext

    init() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: Habit.self, Completion.self, configurations: config)
        context = container.mainContext
    }

    @discardableResult
    private func makeHabits(_ names: [String]) -> [Habit] {
        let habits = names.enumerated().map { Habit(name: $1, order: $0) }
        habits.forEach(context.insert)
        try? context.save()
        return habits
    }

    private func fetchHabits() throws -> [Habit] {
        try context.fetch(FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.order)]))
    }

    // MARK: HabitDeletion

    @Test func eliminaElHabito() throws {
        let habits = makeHabits(["Gym", "Leer", "Meditar"])

        HabitDeletion.delete(habits[1], from: habits, in: context)

        #expect(try fetchHabits().map(\.name) == ["Gym", "Meditar"])
    }

    @Test func eliminaEnCascadaDiasYNotas() throws {
        let habits = makeHabits(["Gym", "Leer"])
        let gym = habits[0]
        gym.toggle(.now, in: context)
        gym.setNote("Pierna", on: .now)
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
        gym.toggle(yesterday, in: context)
        habits[1].toggle(.now, in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Completion>()) == 3)

        HabitDeletion.delete(gym, from: habits, in: context)

        let completions = try context.fetch(FetchDescriptor<Completion>())
        #expect(completions.count == 1)
        #expect(completions.first?.habit?.name == "Leer")
    }

    @Test func reacomodaElOrdenSinHuecos() throws {
        let habits = makeHabits(["A", "B", "C", "D"])

        HabitDeletion.delete(habits[0], from: habits, in: context)

        let remaining = try fetchHabits()
        #expect(remaining.map(\.name) == ["B", "C", "D"])
        #expect(remaining.map(\.order) == [0, 1, 2])
    }

    @Test func nuevoHabitoNoRepiteOrdenTrasEliminar() throws {
        let habits = makeHabits(["A", "B", "C"])
        HabitDeletion.delete(habits[0], from: habits, in: context)

        // AddHabitView usa `habits.count` como orden del siguiente hábito.
        let nextOrder = try fetchHabits().count
        context.insert(Habit(name: "D", order: nextOrder))

        let orders = try fetchHabits().map(\.order)
        #expect(Set(orders).count == orders.count)
        #expect(orders == [0, 1, 2])
    }

    @Test func eliminarElUnicoHabitoDejaLaListaVacia() throws {
        let habits = makeHabits(["Gym"])

        HabitDeletion.delete(habits[0], from: habits, in: context)

        #expect(try fetchHabits().isEmpty)
    }

    // MARK: DeleteRequest (flujo de confirmación)

    @Test func alPedirEliminarSeMuestraLaConfirmacionSinBorrar() throws {
        let habits = makeHabits(["Gym", "Leer"])
        var request = DeleteRequest()
        #expect(!request.isPresented)

        request.request(habits[0])

        #expect(request.isPresented)
        #expect(request.pending?.name == "Gym")
        #expect(try fetchHabits().count == 2)
    }

    @Test func cancelarNoEliminaNada() throws {
        let habits = makeHabits(["Gym", "Leer"])
        var request = DeleteRequest()

        request.request(habits[0])
        request.cancel()

        #expect(!request.isPresented)
        #expect(request.pending == nil)
        #expect(try fetchHabits().map(\.name) == ["Gym", "Leer"])
    }

    @Test func confirmarEliminaElHabitoPendiente() throws {
        let habits = makeHabits(["Gym", "Leer"])
        var request = DeleteRequest()

        request.request(habits[1])
        request.confirm(habits: habits, in: context)

        #expect(!request.isPresented)
        #expect(try fetchHabits().map(\.name) == ["Gym"])
    }

    @Test func confirmarSinPeticionNoHaceNada() throws {
        let habits = makeHabits(["Gym", "Leer"])
        var request = DeleteRequest()

        request.confirm(habits: habits, in: context)

        #expect(try fetchHabits().count == 2)
    }

    @Test func pedirOtroHabitoReemplazaAlPendiente() throws {
        let habits = makeHabits(["Gym", "Leer"])
        var request = DeleteRequest()

        request.request(habits[0])
        request.request(habits[1])
        request.confirm(habits: habits, in: context)

        #expect(try fetchHabits().map(\.name) == ["Gym"])
    }
}

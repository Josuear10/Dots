import SwiftUI
import SwiftData

/// Hoja para crear un nuevo hábito.
struct AddHabitView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let nextOrder: Int

    @State private var name = ""
    /// Días de la semana elegidos (1 = domingo … 7 = sábado). Por defecto, todos.
    @State private var weekdays: Set<Int> = Habit.allWeekdays
    @FocusState private var focused: Bool

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Ej. Ir al gym", text: $name)
                    .font(.title2)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(save)
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text("¿Qué días?")
                        .font(.subheadline.weight(.semibold))
                    WeekdayPicker(selection: $weekdays)
                    Text(weekdays.count == 7
                         ? "Todos los días"
                         : "Los días sin marcar no rompen tu racha.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                Spacer()
            }
            .padding(24)
            .background(Color.white)
            .navigationTitle("Nuevo hábito")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar", action: save)
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty || weekdays.isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard !trimmedName.isEmpty, !weekdays.isEmpty else { return }
        context.insert(Habit(name: trimmedName, order: nextOrder, weekdays: weekdays))
        dismiss()
    }
}

/// Fila de 7 círculos (L M X J V S D) para elegir los días del hábito.
struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    private let calendar = Calendar.current

    var body: some View {
        HStack(spacing: 0) {
            ForEach(calendar.orderedWeekdays, id: \.self) { weekday in
                let isOn = selection.contains(weekday)
                Button {
                    if isOn { selection.remove(weekday) } else { selection.insert(weekday) }
                } label: {
                    Text(calendar.veryShortStandaloneWeekdaySymbols[weekday - 1])
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(isOn ? .white : .black)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(isOn ? Color.black : Color.clear))
                        .overlay(Circle().stroke(Color.black, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .sensoryFeedback(.selection, trigger: isOn)
                .accessibilityLabel(calendar.standaloneWeekdaySymbols[weekday - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .animation(.snappy(duration: 0.2), value: selection)
    }
}

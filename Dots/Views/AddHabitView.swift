import SwiftUI
import SwiftData

/// Hoja para crear un nuevo hábito.
struct AddHabitView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let nextOrder: Int

    @State private var name = ""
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
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        context.insert(Habit(name: trimmedName, order: nextOrder))
        dismiss()
    }
}

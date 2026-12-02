import SwiftUI

/// Pequeño campo para escribir (opcionalmente) una nota tipo diario sobre un día marcado.
/// La nota se guarda al pulsar "Listo" o al cerrarse el editor.
struct NoteEditor: View {
    @Environment(\.palette) private var palette
    let habit: Habit
    let day: Date
    var onDone: () -> Void

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Nota · \(day.formatted(.dateTime.day().month(.wide).locale(.app)))")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                TextField("¿Cómo te fue? (opcional)", text: $text, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...6)
                    .focused($focused)

                Button("Listo", action: finish)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(palette.surface)
            )
        }
        .onAppear {
            text = habit.note(on: day)
            // Si ya hay nota, se muestra para leerla; el teclado sale solo si está vacía.
            focused = text.isEmpty
        }
        .onDisappear(perform: save)
    }

    private func save() {
        habit.setNote(text, on: day)
    }

    private func finish() {
        save()
        focused = false
        onDone()
    }
}

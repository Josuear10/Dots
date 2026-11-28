import SwiftUI
import SwiftData

/// Pantalla de inicio: lista de hábitos y botón "+" arriba a la derecha.
struct HomeView: View {
    @Query(sort: \Habit.order) private var habits: [Habit]
    @State private var showingAdd = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if habits.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(habits) { habit in
                            HabitCard(habit: habit)
                        }
                    }
                    .padding()
                }
            }
            .background(Color.white)
            .navigationTitle("Dots")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        DashboardView()
                    } label: {
                        Image(systemName: "square.grid.3x3")
                    }
                    .disabled(habits.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddHabitView(nextOrder: habits.count)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                DotView(filled: true)
                DotView(filled: true)
                DotView(filled: false)
            }
            Text("Crea tu primer hábito con +")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 160)
    }
}

/// Tarjeta de un hábito. Al tocarla se expande y muestra los dots del mes.
struct HabitCard: View {
    @Environment(\.modelContext) private var context
    let habit: Habit
    @State private var expanded = false
    /// Día cuya nota se está editando (se abre al marcar un dot).
    @State private var noteDay: Date?
    /// Controla el diálogo de confirmación para eliminar.
    @State private var showingDeleteConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(habit.name)
                        .font(.headline)
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(flameColor)
                        Text(streakText)
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .animation(.easeInOut(duration: 0.35), value: flameColor)
                }
                // El menú para eliminar vive solo en el nombre, para no chocar
                // con el gesto de mantener presionado los dots.
                .contextMenu {
                    Button(role: .destructive) {
                        context.delete(habit)
                    } label: {
                        Label("Eliminar hábito", systemImage: "trash")
                    }
                }
                Spacer()
                // Dot grande para marcar el día de hoy
                DotButton(filled: habit.isCompleted(on: .now),
                          size: 28,
                          fillColor: fillColor,
                          onLongPress: { openNote(.now) }) {
                    let filled = habit.toggle(.now, in: context)
                    handleToggle(.now, filled: filled)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy) { expanded.toggle() }
            }

            if expanded {
                VStack(alignment: .leading, spacing: 12) {
                    Text(Period.month.title(for: .now))
                        .font(.subheadline.weight(.semibold))
                    DotsGrid(habit: habit, period: .month,
                             onToggle: handleToggle, onLongPress: openNote)
                }
                .transition(.opacity)
            }

            if let noteDay {
                NoteEditor(habit: habit, day: noteDay) {
                    withAnimation(.snappy) { self.noteDay = nil }
                }
                .id(noteDay)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.black.opacity(0.12), lineWidth: 1)
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                showingDeleteConfirmation = true
            } label: {
                Label("Eliminar", systemImage: "trash")
            }
        }
        .confirmationDialog(
            "¿Eliminar este hábito?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Eliminar", role: .destructive) {
                deleteHabit()
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Esta acción no se puede deshacer. Se eliminarán todos los datos y el progreso de '\(habit.name)'.")
        }
    }

    /// Abre la nota de un día ya marcado (al mantener presionado su dot).
    private func openNote(_ day: Date) {
        withAnimation(.snappy) { noteDay = Calendar.current.startOfDay(for: day) }
    }

    /// Al marcar un día se abre el editor de nota; al desmarcarlo se cierra.
    private func handleToggle(_ day: Date, filled: Bool) {
        let day = Calendar.current.startOfDay(for: day)
        withAnimation(.snappy) {
            if filled {
                noteDay = day
            } else if noteDay == day {
                noteDay = nil
            }
        }
    }

    /// Color de los dots completados, calculado una vez con la racha actual.
    private var fillColor: Color {
        StreakColor.fillColor(for: habit.currentStreak)
    }

    /// La llama va en gris si hoy aún no está marcado (aunque la racha siga viva).
    private var flameColor: Color {
        habit.isCompleted(on: .now) ? StreakColor.color(for: habit.currentStreak) : StreakColor.gray
    }

    private var streakText: String {
        let n = habit.currentStreak
        return n == 1 ? "1 día de racha" : "\(n) días de racha"
    }
    
    /// Elimina el hábito del contexto.
    private func deleteHabit() {
        context.delete(habit)
    }
}

#Preview {
    HomeView()
        .modelContainer(for: [Habit.self, Completion.self], inMemory: true)
}

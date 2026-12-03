import SwiftUI
import SwiftData

/// Pantalla de inicio: lista de hábitos y botón "+" arriba a la derecha.
struct HomeView: View {
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Environment(\.modelContext) private var context
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAdd = false
    /// Hábito pendiente de confirmar para eliminar.
    @State private var deleteRequest = DeleteRequest()

    var body: some View {
        NavigationStack {
            Group {
                if habits.isEmpty {
                    ScrollView { emptyState }
                } else {
                    habitList
                }
            }
            .background(palette.background)
            .navigationTitle("Dots")
            .navigationSubtitle(Date.now.headerTitle())
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        DashboardView()
                    } label: {
                        Label("Historial y ajustes", systemImage: "calendar")
                    }
                    .disabled(habits.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("Nuevo hábito", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.ink)
                }
            }
            // Los avisos llevan la racha del día: se actualizan cada vez que se abre la app.
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                habits.forEach(ReminderScheduler.shared.refresh)
            }
            .sheet(isPresented: $showingAdd) {
                AddHabitView(nextOrder: habits.count)
            }
            .alert(
                "¿Eliminar este hábito?",
                isPresented: Binding(
                    get: { deleteRequest.isPresented },
                    set: { if !$0 { deleteRequest.cancel() } }
                ),
                presenting: deleteRequest.pending
            ) { _ in
                Button("Eliminar", role: .destructive) {
                    withAnimation(.snappy) {
                        deleteRequest.confirm(habits: habits, in: context)
                    }
                }
                Button("Cancelar", role: .cancel) {
                    deleteRequest.cancel()
                }
            } message: { habit in
                Text("Se eliminarán todos los días marcados y notas de \"\(habit.name)\". Esta acción no se puede deshacer.")
            }
        }
    }

    /// Lista de hábitos. Se usa `List` (con estilo de tarjetas) porque
    /// `swipeActions` solo funciona dentro de un `List`.
    private var habitList: some View {
        List {
            TodayProgressCard(summary: DailySummary(habits.map(HabitSnapshot.init), on: .now))
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                .listRowBackground(palette.background)

            ForEach(habits) { habit in
                HabitCard(habit: habit) {
                    deleteRequest.request(habit)
                }
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                .listRowBackground(palette.background)
                // Deslizar ligeramente a la izquierda muestra la basura en rojo.
                // Sin "full swipe": siempre hay que tocar el icono y confirmar.
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button {
                        deleteRequest.request(habit)
                    } label: {
                        Label("Eliminar", systemImage: "trash")
                            .labelStyle(.iconOnly)
                    }
                    .tint(.red)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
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
    @Environment(\.palette) private var palette
    @AppStorage(SettingsKey.allowPastDays) private var allowPastDays = false
    /// Cambia al tocar un día bloqueado: muestra el aviso unos segundos.
    @State private var lockedHintToken = 0
    let habit: Habit
    /// Pide eliminar el hábito (la confirmación la muestra `HomeView`).
    var onDelete: () -> Void = {}
    @State private var expanded = false
    /// Día cuya nota se está editando (se abre al marcar un dot).
    @State private var noteDay: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.name)
                        .font(.headline)
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(flameColor)
                        Text(StreakText.text(for: habit.currentStreak))
                            .foregroundStyle(.secondary)
                        // Los días programados se ven en la tira de la semana.
                        if habit.reminderEnabled {
                            Image(systemName: "bell.fill")
                                .foregroundStyle(.secondary)
                                .padding(.leading, 4)
                            Text(habit.reminderTimeText)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline)
                    .lineLimit(1)
                    .animation(.easeInOut(duration: 0.35), value: flameColor)
                }
                // El menú para eliminar vive solo en el nombre, para no chocar
                // con el gesto de mantener presionado los dots.
                .contextMenu {
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
                        Label("Eliminar hábito", systemImage: "trash")
                    }
                }
                Spacer()
                // Dot grande para marcar el día de hoy
                DotButton(filled: habit.isCompleted(on: .now),
                          size: 36,
                          isToday: true,
                          isOffDay: !habit.isScheduled(on: .now),
                          fillColor: fillColor,
                          checkmarkColor: palette.checkmarkColor(for: habit.currentStreak),
                          accessibilityName: habit.name,
                          onLongPress: { openNote(.now) }) {
                    let filled = habit.toggle(.now, in: context)
                    ReminderScheduler.shared.refresh(habit)
                    handleToggle(.now, filled: filled)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(duration: 0.45, bounce: 0.15)) { expanded.toggle() }
            }

            // Siempre se ve la semana actual; al tocar la tarjeta se amplía al mes.
            VStack(alignment: .leading, spacing: 8) {
                if expanded {
                    Text(Period.month.title(for: .now))
                        .font(.subheadline.weight(.semibold))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                DotsGrid(habit: habit, period: expanded ? .month : .week,
                         onToggle: handleToggle, onLongPress: openNote,
                         allowPastDays: allowPastDays,
                         onLockedTap: { withAnimation(.snappy) { lockedHintToken += 1 } })
                if lockedHintToken > 0 {
                    LockedDayHint()
                }
            }
            .task(id: lockedHintToken) {
                guard lockedHintToken > 0 else { return }
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { lockedHintToken = 0 }
            }

            if let noteDay {
                NoteEditor(habit: habit, day: noteDay) {
                    withAnimation(.snappy) { self.noteDay = nil }
                }
                .id(noteDay)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(14)
        .background(palette.surface, in: .rect(cornerRadius: 18))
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
        palette.fillColor(for: habit.currentStreak)
    }

    /// La llama va en gris si hoy aún no está marcado (aunque la racha siga viva).
    private var flameColor: Color {
        habit.isCompleted(on: .now) ? palette.streakColor(for: habit.currentStreak) : palette.inactive
    }
}

#Preview {
    HomeView()
        .modelContainer(for: [Habit.self, Completion.self], inMemory: true)
}

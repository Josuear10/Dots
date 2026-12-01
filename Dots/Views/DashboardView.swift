import SwiftUI
import SwiftData

/// Dashboard: filtra por hábito y muestra la racha por semana, mes o año.
struct DashboardView: View {
    @Query(sort: \Habit.order) private var habits: [Habit]
    @Environment(\.palette) private var palette
    @AppStorage(SettingsKey.allowPastDays) private var allowPastDays = false
    /// Cambia al tocar un día bloqueado: muestra el aviso unos segundos.
    @State private var lockedHintToken = 0

    @State private var selectedID: PersistentIdentifier?
    @State private var period: Period = .month
    @State private var reference = Date.now
    @State private var noteDay: Date?

    private let calendar = Calendar.current

    private var selected: Habit? {
        habits.first { $0.persistentModelID == selectedID } ?? habits.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                habitFilter

                Picker("Periodo", selection: $period) {
                    ForEach(Period.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                if let habit = selected {
                    periodHeader
                    DotsGrid(habit: habit, period: period, reference: reference,
                             onToggle: handleToggle,
                             onLongPress: { day in withAnimation(.snappy) { noteDay = day } },
                             allowPastDays: allowPastDays,
                             onLockedTap: { withAnimation(.snappy) { lockedHintToken += 1 } })
                    if lockedHintToken > 0 {
                        LockedDayHint()
                    }
                    if let noteDay {
                        NoteEditor(habit: habit, day: noteDay) {
                            withAnimation(.snappy) { self.noteDay = nil }
                        }
                        .id(noteDay)
                        .transition(.opacity)
                    }
                    stats(for: habit)
                }
            }
            .padding()
        }
        .background(palette.background)
        .navigationTitle("Dashboard")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Ajustes")
            }
        }
        .task(id: lockedHintToken) {
            guard lockedHintToken > 0 else { return }
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { lockedHintToken = 0 }
        }
        .onChange(of: period) { reference = .now }
        .onChange(of: selectedID) { noteDay = nil }
    }

    // Chips para elegir el hábito
    private var habitFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(habits) { habit in
                    let isSelected = habit.persistentModelID == selected?.persistentModelID
                    Button {
                        selectedID = habit.persistentModelID
                    } label: {
                        Text(habit.name)
                            .font(.subheadline)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(isSelected ? palette.onInk : palette.ink)
                            .background(Capsule().fill(isSelected ? palette.ink : Color.clear))
                            .overlay(Capsule().stroke(palette.ink, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // Título del periodo con flechas para navegar
    private var periodHeader: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(period.title(for: reference))
                .font(.headline)
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
                .disabled(isCurrentPeriod)
        }
    }

    private func stats(for habit: Habit) -> some View {
        let interval = calendar.dateInterval(of: period.component, for: reference)
        let days = interval.map { calendar.days(in: $0) } ?? []
        let done = habit.completedDays
        let count = days.filter { done.contains($0) }.count

        return HStack {
            stat("\(habit.currentStreak)", "Racha actual")
            Spacer()
            stat("\(habit.bestStreak)", "Mejor racha")
            Spacer()
            stat("\(count)", "En este periodo")
        }
        .padding(.top, 8)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title2.weight(.semibold))
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func handleToggle(_ day: Date, filled: Bool) {
        withAnimation(.snappy) {
            if filled {
                noteDay = day
            } else if noteDay == day {
                noteDay = nil
            }
        }
    }

    private var isCurrentPeriod: Bool {
        calendar.isDate(reference, equalTo: .now, toGranularity: period.component)
    }

    private func shift(_ value: Int) {
        if let newDate = calendar.date(byAdding: period.component, value: value, to: reference) {
            reference = newDate
        }
    }
}

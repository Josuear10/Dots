import SwiftUI
import SwiftData
import UIKit

/// Hoja para crear un nuevo hábito.
struct AddHabitView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    let nextOrder: Int

    @State private var name = ""
    /// Días de la semana elegidos (1 = domingo … 7 = sábado). Por defecto, todos.
    @State private var weekdays: Set<Int> = Habit.allWeekdays
    @State private var reminderOn = false
    @State private var reminderTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? .now
    /// El usuario negó el permiso de notificaciones.
    @State private var notificationsDenied = false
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

                reminderSection
                    .padding(.top, 24)

                Spacer()
            }
            .padding(24)
            .background(palette.background)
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
        .presentationDetents([.medium, .large])
    }

    private var reminderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(isOn: $reminderOn.animation(.snappy)) {
                    Label("Recordatorio", systemImage: "bell")
                        .font(.subheadline.weight(.semibold))
                }
                .tint(palette.ink)
            }
            if reminderOn {
                DatePicker("Hora", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .font(.subheadline)
                Text(weekdays.count == 7
                     ? "Te avisaremos todos los días a esta hora."
                     : "Te avisaremos solo los días elegidos.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if notificationsDenied {
                HStack(spacing: 4) {
                    Text("Las notificaciones están desactivadas.")
                    Button("Abrir Ajustes") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .fontWeight(.semibold)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .onChange(of: reminderOn) { _, isOn in
            guard isOn else { return }
            Task {
                let granted = await ReminderScheduler.shared.requestAuthorization()
                withAnimation(.snappy) {
                    notificationsDenied = !granted
                    if !granted { reminderOn = false }
                }
            }
        }
    }

    private func save() {
        guard !trimmedName.isEmpty, !weekdays.isEmpty else { return }
        let habit = Habit(name: trimmedName, order: nextOrder, weekdays: weekdays)
        if reminderOn {
            let time = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            habit.reminderEnabled = true
            habit.reminderHour = time.hour ?? 9
            habit.reminderMinute = time.minute ?? 0
        }
        context.insert(habit)
        if habit.reminderEnabled {
            Task { await ReminderScheduler.shared.schedule(habit) }
        }
        dismiss()
    }
}

/// Fila de 7 círculos (L M X J V S D) para elegir los días del hábito.
struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    @Environment(\.palette) private var palette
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
                        .foregroundStyle(isOn ? palette.onInk : palette.ink)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(isOn ? palette.ink : Color.clear))
                        .overlay(Circle().stroke(palette.ink, lineWidth: 1))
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

import SwiftUI

/// Ajustes: apariencia, tema de color y si se pueden marcar días pasados.
struct SettingsView: View {
    @AppStorage(SettingsKey.appearance) private var appearance = Appearance.default
    @AppStorage(SettingsKey.theme) private var theme = Theme.default
    @AppStorage(SettingsKey.allowPastDays) private var allowPastDays = false
    @Environment(\.palette) private var palette

    var body: some View {
        Form {
            Section("Apariencia") {
                Picker("Apariencia", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(palette.surface)
            }

            Section {
                ForEach(Theme.allCases) { option in
                    ThemeRow(theme: option, isSelected: option == theme) {
                        withAnimation(.easeInOut(duration: 0.3)) { theme = option }
                    }
                    .listRowBackground(palette.surface)
                }
            } header: {
                Text("Color")
            } footer: {
                Text("Cambia el color de los dots, los botones y la escala de tu racha.")
            }

            Section {
                Toggle("Marcar días pasados", isOn: $allowPastDays)
                    .tint(palette.ink)
                    .listRowBackground(palette.surface)
            } header: {
                Text("Registro")
            } footer: {
                Text("Por defecto solo puedes marcar hoy y ayer. Actívalo para registrar o corregir cualquier día anterior.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .navigationTitle("Ajustes")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: theme)
    }
}

/// Fila de un tema: nombre, muestra de la escala de racha y marca si está elegido.
private struct ThemeRow: View {
    let theme: Theme
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = theme.palette(for: colorScheme)
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(palette.ink)
                    .frame(width: 22, height: 22)
                Text(theme.title)
                    .foregroundStyle(.primary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(palette.streakHexes, id: \.self) { hex in
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 10, height: 10)
                    }
                }
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .opacity(isSelected ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    NavigationStack { SettingsView() }
}

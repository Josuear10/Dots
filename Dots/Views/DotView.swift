import SwiftUI

/// Un "dot": círculo sin relleno que se rellena al completar el hábito.
/// El color del relleno (`fillColor`) depende de la racha actual del hábito.
struct DotView: View {
    @Environment(\.palette) private var palette
    var filled: Bool
    var size: CGFloat = 14
    var isFuture: Bool = false
    var isToday: Bool = false
    /// Día no programado para el hábito: el círculo se ve atenuado (se puede marcar igual).
    var isOffDay: Bool = false
    /// Relleno al estar marcado. `nil` = color del tema.
    var fillColor: Color? = nil
    /// Reserva espacio debajo del dot para el indicador de nota.
    var showsNoteIndicator: Bool = false
    var hasNote: Bool = false

    var body: some View {
        if showsNoteIndicator {
            VStack(spacing: 3) {
                dot
                Circle()
                    .fill(Color.gray.opacity(hasNote ? 0.6 : 0))
                    .frame(width: noteSize, height: noteSize)
            }
        } else {
            dot
        }
    }

    private var noteSize: CGFloat { max(3, size * 0.2) }

    private var dot: some View {
        let fill = fillColor ?? palette.ink
        return Circle()
            .fill(filled ? fill : Color.clear)
            .overlay(
                Circle().stroke((filled ? fill : palette.ink).opacity(isFuture ? 0.15 : 1),
                                lineWidth: isToday ? 2 : 1)
            )
            .frame(width: size, height: size)
            .opacity(isOffDay && !filled ? 0.3 : 1)
            .animation(.snappy(duration: 0.2), value: filled)
            .animation(.easeInOut(duration: 0.35), value: fill)
    }
}

/// Dot que se puede tocar (marca/desmarca) y mantener presionado (ver/editar nota).
struct DotButton: View {
    var filled: Bool
    var size: CGFloat = 14
    var isFuture: Bool = false
    var isToday: Bool = false
    var isOffDay: Bool = false
    /// Día pasado que no se puede marcar/desmarcar (ver Ajustes › Marcar días pasados).
    var isLocked: Bool = false
    var fillColor: Color? = nil
    var showsNoteIndicator: Bool = false
    var hasNote: Bool = false
    /// Al mantener presionado un dot marcado. Si es `nil`, no hay gesto largo.
    var onLongPress: (() -> Void)? = nil
    /// Al tocar un día bloqueado.
    var onLockedTap: (() -> Void)? = nil
    var action: () -> Void

    /// Cambia cada vez que se reconoce el gesto largo, para disparar la vibración.
    @State private var longPressCount = 0

    private var canLongPress: Bool { filled && !isFuture && onLongPress != nil }
    private var canToggle: Bool { !isFuture && !isLocked }

    var body: some View {
        DotView(filled: filled, size: size, isFuture: isFuture, isToday: isToday,
                isOffDay: isOffDay, fillColor: fillColor,
                showsNoteIndicator: showsNoteIndicator, hasNote: hasNote)
            .padding(4)
            .contentShape(Rectangle())
            .onTapGesture {
                if canToggle {
                    action()
                } else if isLocked && !isFuture {
                    onLockedTap?()
                }
            }
            .onLongPressGesture(minimumDuration: 0.4) {
                guard canLongPress else { return }
                longPressCount += 1
                onLongPress?()
            }
            .sensoryFeedback(.impact(weight: .light), trigger: filled)
            .sensoryFeedback(.impact(weight: .medium), trigger: longPressCount)
            .accessibilityElement()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(filled ? "Marcado" : "Sin marcar")
            .accessibilityHint(isLocked ? "Día bloqueado" : (isOffDay ? "Día no programado" : ""))
            .accessibilityAction { if canToggle { action() } }
            .accessibilityAction(named: "Ver o editar nota") {
                if canLongPress { onLongPress?() }
            }
    }
}

/// Aviso que aparece al tocar un día bloqueado.
struct LockedDayHint: View {
    var body: some View {
        Label(DayMarking.lockedHint, systemImage: "lock")
            .font(.caption)
            .foregroundStyle(.secondary)
            .transition(.opacity)
    }
}

#Preview {
    let palette = Theme.classic.palette(for: .light)
    HStack {
        DotView(filled: false)
        DotView(filled: true)
        DotView(filled: true, fillColor: palette.fillColor(for: 4))
        DotView(filled: true, fillColor: palette.fillColor(for: 10), showsNoteIndicator: true, hasNote: true)
        DotView(filled: true, fillColor: palette.fillColor(for: 50))
        DotView(filled: true, fillColor: palette.fillColor(for: 150))
        DotView(filled: true, fillColor: palette.fillColor(for: 400))
        DotView(filled: false, isToday: true)
        DotView(filled: false, isFuture: true)
        DotView(filled: false, isOffDay: true)
    }
    .padding()
}

import SwiftUI

/// Un "dot": círculo sin relleno que se rellena al completar el hábito.
/// El color del relleno (`fillColor`) depende de la racha actual del hábito.
struct DotView: View {
    var filled: Bool
    var size: CGFloat = 14
    var isFuture: Bool = false
    var isToday: Bool = false
    /// Día no programado para el hábito: el círculo se ve atenuado (se puede marcar igual).
    var isOffDay: Bool = false
    var fillColor: Color = .black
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
        Circle()
            .fill(filled ? fillColor : Color.clear)
            .overlay(
                Circle().stroke((filled ? fillColor : Color.black).opacity(isFuture ? 0.15 : 1),
                                lineWidth: isToday ? 2 : 1)
            )
            .frame(width: size, height: size)
            .opacity(isOffDay && !filled ? 0.3 : 1)
            .animation(.snappy(duration: 0.2), value: filled)
            .animation(.easeInOut(duration: 0.35), value: fillColor)
    }
}

/// Dot que se puede tocar (marca/desmarca) y mantener presionado (ver/editar nota).
struct DotButton: View {
    var filled: Bool
    var size: CGFloat = 14
    var isFuture: Bool = false
    var isToday: Bool = false
    var isOffDay: Bool = false
    var fillColor: Color = .black
    var showsNoteIndicator: Bool = false
    var hasNote: Bool = false
    /// Al mantener presionado un dot marcado. Si es `nil`, no hay gesto largo.
    var onLongPress: (() -> Void)? = nil
    var action: () -> Void

    /// Cambia cada vez que se reconoce el gesto largo, para disparar la vibración.
    @State private var longPressCount = 0

    private var canLongPress: Bool { filled && !isFuture && onLongPress != nil }

    var body: some View {
        DotView(filled: filled, size: size, isFuture: isFuture, isToday: isToday,
                isOffDay: isOffDay, fillColor: fillColor, showsNoteIndicator: showsNoteIndicator, hasNote: hasNote)
            .padding(4)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isFuture else { return }
                action()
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
            .accessibilityHint(isOffDay ? "Día no programado" : "")
            .accessibilityAction { if !isFuture { action() } }
            .accessibilityAction(named: "Ver o editar nota") {
                if canLongPress { onLongPress?() }
            }
    }
}

#Preview {
    HStack {
        DotView(filled: false)
        DotView(filled: true)
        DotView(filled: true, fillColor: StreakColor.fillColor(for: 4))
        DotView(filled: true, fillColor: StreakColor.fillColor(for: 10), showsNoteIndicator: true, hasNote: true)
        DotView(filled: true, fillColor: StreakColor.fillColor(for: 50))
        DotView(filled: true, fillColor: StreakColor.fillColor(for: 150))
        DotView(filled: true, fillColor: StreakColor.fillColor(for: 400))
        DotView(filled: false, isToday: true)
        DotView(filled: false, isFuture: true)
        DotView(filled: false, isOffDay: true)
    }
    .padding()
}

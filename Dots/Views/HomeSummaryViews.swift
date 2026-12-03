import SwiftUI

/// Tarjeta del progreso de hoy: "1 de 2 completados" y una barra.
struct TodayProgressCard: View {
    @Environment(\.palette) private var palette
    let summary: DailySummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.title)
                    .font(.headline)
                Spacer()
                Text(summary.hint)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { proxy in
                Capsule()
                    .fill(palette.ink.opacity(0.1))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(palette.ink)
                            .frame(width: proxy.size.width * summary.fraction)
                    }
            }
            .frame(height: 6)
            .animation(.snappy, value: summary.fraction)
        }
        .padding(14)
        .background(palette.surface, in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progreso de hoy")
        .accessibilityValue("\(summary.title). \(summary.hint)")
    }
}

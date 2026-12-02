import SwiftUI

/// Tiempos de la pantalla de carga. El total (visible + desvanecido)
/// nunca supera `maxTotal`.
enum SplashTiming {
    static let maxTotal: Duration = .seconds(2)
    /// Tiempo que el logo se queda en pantalla.
    static let visible: Duration = .milliseconds(1500)
    /// Duración del desvanecido hacia la pantalla principal.
    static let fade: Duration = .milliseconds(350)

    static var total: Duration { visible + fade }

    static var fadeSeconds: Double {
        Double(fade.components.seconds) + Double(fade.components.attoseconds) / 1e18
    }
}

/// Pantalla de carga: fondo del tema y el dot del logo "respirando".
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @State private var pulsing = false

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            DotLogo(size: 112, color: palette.ink)
                .scaleEffect(pulsing ? 0.9 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.75).repeatForever(autoreverses: true),
                           value: pulsing)
        }
        .onAppear { pulsing = true }
        .accessibilityElement()
        .accessibilityLabel("Cargando Dots")
    }
}

/// El dot del icono de la app, dibujado en SwiftUI (degradado suave y sombra).
struct DotLogo: View {
    var size: CGFloat
    var color: Color = Color(hex: 0x111111)

    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [color.opacity(0.88), color],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.22), radius: size * 0.16, y: size * 0.14)
    }
}

/// Raíz de la app: aplica la apariencia (claro/oscuro) y el tema de color de Ajustes,
/// muestra `HomeView` debajo (para que cargue sus datos) y encima la pantalla de carga.
struct RootView: View {
    @AppStorage(SettingsKey.appearance) private var appearance = Appearance.default
    @AppStorage(SettingsKey.theme) private var theme = Theme.default
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingSplash = true

    var body: some View {
        let palette = theme.palette(for: colorScheme)
        ZStack {
            HomeView()
            if showingSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .environment(\.palette, palette)
        // Los textos están en español: fechas y selectores también.
        .environment(\.locale, .app)
        .tint(palette.ink)
        .onAppear(perform: applyAppearance)
        .onChange(of: appearance) { applyAppearance() }
        .task {
            try? await Task.sleep(for: SplashTiming.visible)
            withAnimation(.easeOut(duration: SplashTiming.fadeSeconds)) {
                showingSplash = false
            }
        }
    }

    /// Se aplica a la ventana (y no con `preferredColorScheme`) para que
    /// "Sistema" vuelva a seguir al iPhone sin reiniciar la app.
    private func applyAppearance() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = appearance.interfaceStyle
            }
        }
    }
}

#Preview("Splash") {
    SplashView()
}

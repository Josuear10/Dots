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

/// Pantalla de carga: fondo blanco y el dot del logo "respirando".
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            DotLogo(size: 112)
                .scaleEffect(pulsing ? 0.9 : 1)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.75).repeatForever(autoreverses: true),
                           value: pulsing)
        }
        .onAppear { pulsing = true }
        .accessibilityElement()
        .accessibilityLabel("Cargando Dots")
    }
}

/// El dot del icono de la app, dibujado en SwiftUI (mismo degradado y sombra).
struct DotLogo: View {
    var size: CGFloat

    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color(red: 0.17, green: 0.17, blue: 0.19),
                             Color(red: 0.06, green: 0.06, blue: 0.07)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.22), radius: size * 0.16, y: size * 0.14)
    }
}

/// Raíz de la app: muestra `HomeView` debajo (para que cargue sus datos)
/// y encima la pantalla de carga, que se desvanece al terminar.
struct RootView: View {
    @State private var showingSplash = true

    var body: some View {
        ZStack {
            HomeView()
            if showingSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .task {
            try? await Task.sleep(for: SplashTiming.visible)
            withAnimation(.easeOut(duration: SplashTiming.fadeSeconds)) {
                showingSplash = false
            }
        }
    }
}

#Preview("Splash") {
    SplashView()
}

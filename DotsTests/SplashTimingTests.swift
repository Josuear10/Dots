import Testing
@testable import Dots

struct SplashTimingTests {
    @Test func laCargaNuncaSuperaDosSegundos() {
        #expect(SplashTiming.total <= SplashTiming.maxTotal)
        #expect(SplashTiming.maxTotal == .seconds(2))
    }

    @Test func tiemposPositivos() {
        #expect(SplashTiming.visible > .zero)
        #expect(SplashTiming.fade > .zero)
    }

    @Test func fadeEnSegundosCoincideConDuration() {
        #expect(abs(SplashTiming.fadeSeconds - 0.35) < 0.0001)
    }
}

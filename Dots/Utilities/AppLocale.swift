import Foundation

extension Locale {
    /// Idioma de la app. Los textos están escritos en español, así que las fechas,
    /// los días y las horas también se muestran en español. Se conserva la región
    /// del usuario (formato de 12/24 h, primer día de la semana…).
    static var app: Locale { app(from: .current) }

    /// La misma configuración regional que `base`, pero en español.
    static func app(from base: Locale) -> Locale {
        var components = Locale.Components(locale: base)
        components.languageComponents = Locale.Language.Components(languageCode: .spanish, region: base.region)
        return Locale(components: components)
    }
}

extension Calendar {
    /// Copia del calendario con los nombres de días y meses en el idioma de la app.
    /// Mantiene el primer día de la semana que tenga configurado.
    func localized(_ locale: Locale = .app) -> Calendar {
        var calendar = self
        let firstWeekday = calendar.firstWeekday
        calendar.locale = locale
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    /// Huecos antes del primer día de una cuadrícula de 7 columnas
    /// que empieza en `firstWeekday`.
    func leadingBlanks(before day: Date) -> Int {
        (component(.weekday, from: day) - firstWeekday + 7) % 7
    }
}

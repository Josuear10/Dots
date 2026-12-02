import Foundation

/// Periodos para visualizar los dots.
enum Period: String, CaseIterable, Identifiable {
    case week = "Semana"
    case month = "Mes"
    case year = "Año"

    var id: Self { self }

    var component: Calendar.Component {
        switch self {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    /// Título legible del periodo que contiene `date`.
    func title(for date: Date, calendar: Calendar = .current) -> String {
        switch self {
        case .week:
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: date),
                  let end = calendar.date(byAdding: .day, value: -1, to: interval.end) else { return "" }
            let style = Date.FormatStyle.dateTime.day().month(.abbreviated).locale(.app)
            return "\(interval.start.formatted(style)) – \(end.formatted(style))"
        case .month:
            return date.formatted(.dateTime.month(.wide).year().locale(.app)).capitalizedFirst()
        case .year:
            return date.formatted(.dateTime.year())
        }
    }
}

extension Calendar {
    /// Todos los días dentro de un intervalo.
    func days(in interval: DateInterval) -> [Date] {
        var result: [Date] = []
        var day = startOfDay(for: interval.start)
        while day < interval.end {
            result.append(day)
            day = date(byAdding: .day, value: 1, to: day)!
        }
        return result
    }

    /// Días de la semana (1 = domingo … 7 = sábado) empezando por el primer día configurado.
    var orderedWeekdays: [Int] {
        (0..<7).map { (firstWeekday - 1 + $0) % 7 + 1 }
    }

    /// Iniciales de los días de la semana en español, empezando por el primer día
    /// configurado (ej. L M X J V S D).
    var orderedWeekdaySymbols: [String] {
        let symbols = localized().veryShortStandaloneWeekdaySymbols
        let start = firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }
}

import Foundation

/// The daily figures behind an existing history row. Missing readings stay gaps, never zero.
struct UsageTrend: Codable, Hashable, Sendable {
    struct Point: Codable, Hashable, Identifiable, Sendable {
        let date: Date
        let value: Double?
        var id: Date { date }
    }

    let measure: UsageMeasure
    let points: [Point]
    let reportingTimeZone: TimeZone
    /// A provider's full-window total takes precedence over the sum of its daily readings.
    let reportedTotal: Double?

    init?(window: UsageWindow, preferred: [UsageMeasure], history: UsageHistory) {
        guard let offsets = window.dayOffsets, offsets.count > 1 else { return nil }
        let dates = UsageHistory.dayStarts(offsets, now: history.asOf, calendar: history.calendar).sorted()
        guard
            let measure = (preferred + UsageMeasure.allCases).first(where: { measure in
                dates.contains { history.days[$0]?.totals[measure] != nil }
            })
        else { return nil }
        self.measure = measure
        points = dates.map { Point(date: $0, value: history.days[$0]?.totals[measure]) }
        reportingTimeZone = history.calendar.timeZone
        reportedTotal = history.reported[window]?[measure]
    }

    func points(inLast dayCount: Int) -> [Point] {
        Array(points.suffix(max(0, dayCount)))
    }

    func total(inLast dayCount: Int) -> Double? {
        if dayCount >= points.count, let reportedTotal { return reportedTotal }
        let values = points(inLast: dayCount).compactMap(\.value)
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    func reading(_ value: Double) -> String {
        MetricFormatter.string(for: measure.metricValue(value), style: .row)
    }

    func dayLabel(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(timeZone: reportingTimeZone).month(.abbreviated).day())
    }
}

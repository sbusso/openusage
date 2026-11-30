import SwiftUI

/// A compact graph under the existing Last 30 Days (or Prior 30 Days) figure.
struct UsageTrendView: View {
    let trend: UsageTrend
    @State private var dayCount = 7

    private let height: CGFloat = 32

    var body: some View {
        let points = trend.points(inLast: dayCount)
        let peak = max(1, points.compactMap(\.value).max() ?? 0)
        let reported = points.count { $0.value != nil }
        let partial = reported < points.count && !(dayCount >= trend.points.count && trend.reportedTotal != nil)
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Picker("History Range", selection: $dayCount) {
                    Text("7 Days").tag(7)
                    Text("30 Days").tag(30)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.mini)
                .frame(width: 130)
                Spacer(minLength: 0)
                Text(
                    trend.total(inLast: dayCount).map {
                        "\(partial ? "Partial: " : "")\(trend.reading($0))"
                    } ?? "No Daily Data"
                )
                .monospacedDigit()
                .lineLimit(1)
            }
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(points) { point in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(point.value == nil ? Color.secondary.opacity(0.2) : Theme.severityColor(.normal))
                        .frame(maxWidth: .infinity)
                        .frame(height: barHeight(point.value, peak: peak))
                        .accessibilityElement()
                        .accessibilityLabel(trend.dayLabel(point.date))
                        .accessibilityValue(point.value.map(trend.reading) ?? "Not Reported")
                }
            }
            .frame(height: height, alignment: .bottom)
            .accessibilityLabel("Daily Usage")
            HStack {
                if let first = points.first, let last = points.last {
                    Text(trend.dayLabel(first.date))
                    Spacer(minLength: 0)
                    Text(trend.dayLabel(last.date))
                }
            }
            .foregroundStyle(.secondary)
            if reported < points.count {
                Text("Daily data: \(reported) of \(points.count) days reported")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 10))
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private func barHeight(_ value: Double?, peak: Double) -> CGFloat {
        guard let value else { return 1 }
        return value > 0 ? max(3, height * min(1, value / peak)) : 2
    }
}

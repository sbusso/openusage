import SwiftUI

struct DashboardMetricRow: View {
    let model: DashboardRowModel
    var style = DashboardStyle.compact
    var classicAmountWord = ""
    var onToggleMeterStyle: (() -> Void)?
    var onToggleResetDisplay: (() -> Void)?
    var paceTooltip: String?
    var valueTooltip: String?
    var resetTooltip: String?
    var figure: (AnyView) -> AnyView = { $0 }
    /// The account the label names, blurred with the other names while Hide From Screen Share is on.
    var account: Provider?

    static let font: Font = .system(size: 12)
    static let resetFont: Font = .system(size: 11)

    var body: some View {
        Group {
            switch model.mark {
            case .bar(let fill, let severity, let value, let reset, let isUsedUp):
                if style == .classic {
                    classicBar(fill: fill, severity: severity, value: value, reset: reset, isUsedUp: isUsedUp)
                } else {
                    HStack(spacing: DashboardGrid.columnGap) {
                        label
                            .frame(width: DashboardGrid.labelWidth, alignment: .leading)
                        LevelIndicator(fill: fill, severity: severity, paceMark: model.paceMark)
                            .frame(height: DashboardGrid.levelHeight)
                            .hoverTooltip(paceTooltip)
                        valueText(value, severity: severity)
                            .frame(width: DashboardGrid.valueWidth, alignment: .trailing)
                        resetText(reset, isUsedUp: isUsedUp)
                            .frame(width: model.showsClockTimes ? DashboardGrid.clockResetWidth : DashboardGrid.resetWidth, alignment: .trailing)
                    }
                    .opacity(model.isFaded ? 0.5 : 1)
                }
            case .value(let text, let detail, let severity):
                HStack(alignment: .firstTextBaseline, spacing: DashboardGrid.columnGap) {
                    label
                    Spacer(minLength: 0)
                    figure(AnyView(
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(text)
                                .foregroundStyle(Self.figureStyle(severity))
                            if let detail {
                                Text(" · \(detail)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .fixedSize()
                        .accessibilityValue(Self.expiryAccessibilityValue(severity) ?? "")
                    ))
                }
            }
        }
        .font(Self.font)
        .frame(maxWidth: .infinity, minHeight: DashboardGrid.rowHeight, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func classicBar(fill: Double, severity: WidgetData.MeterSeverity, value: String, reset: String?, isUsedUp: Bool) -> some View {
        let paceSeverity = model.paceSeverity ?? severity
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                label.font(.system(size: 13, weight: .semibold))
                if let note = model.paceNote {
                    Spacer(minLength: 0)
                    paceCallout(note, isUsedUp: isUsedUp)
                }
            }
            LevelIndicator(fill: fill, severity: paceSeverity, paceMark: model.paceMark)
                .frame(height: 9)
                .hoverTooltip(paceTooltip)
            HStack(alignment: .firstTextBaseline) {
                valueText(classicAmountWord.isEmpty ? value : "\(value) \(classicAmountWord)", severity: severity)
                Spacer(minLength: 8)
                if reset != nil {
                    resetText(reset.map { "Resets \($0)" }, isUsedUp: isUsedUp)
                }
            }
        }
        .padding(.vertical, 9)
        .opacity(model.isFaded ? 0.5 : 1)
    }

    @ViewBuilder
    private func paceCallout(_ note: String, isUsedUp: Bool) -> some View {
        let text = HStack(spacing: 3) {
            if model.paceSeverity == .critical {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Theme.severityTextColor(.critical))
                    .accessibilityHidden(true)
            }
            Text(note)
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .fixedSize()
        if model.paceSeverity == .critical, !isUsedUp, let onToggleResetDisplay {
            Button(action: onToggleResetDisplay) { text }
                .buttonStyle(.plain)
        } else {
            text
        }
    }

    @ViewBuilder
    private var label: some View {
        if let account {
            Text(model.label)
                .lineLimit(1)
                .truncationMode(account.isNamedByEmail ? .middle : .tail)
                .concealingAccountName(of: account)
        } else {
            Text(model.label)
                .lineLimit(1)
        }
    }

    /// A figure keeps the row's colour until it warns.
    private static func figureStyle(_ severity: WidgetData.MeterSeverity) -> AnyShapeStyle {
        severity == .normal ? AnyShapeStyle(.primary) : AnyShapeStyle(Theme.severityTextColor(severity))
    }

    private static func amountStyle(_ severity: WidgetData.MeterSeverity) -> AnyShapeStyle {
        severity == .normal ? AnyShapeStyle(.secondary) : AnyShapeStyle(Theme.severityTextColor(severity))
    }

    static func expiryAccessibilityValue(_ severity: WidgetData.MeterSeverity) -> String? {
        switch severity {
        case .normal: nil
        case .warning: "a reset expires within 7 days"
        case .critical: "a reset expires within 48 hours"
        }
    }

    @ViewBuilder
    private func valueText(_ value: String, severity: WidgetData.MeterSeverity) -> some View {
        let text = Text(value)
            .foregroundStyle(Self.amountStyle(severity))
            .monospacedDigit()
            .lineLimit(1)
            .contentTransition(.numericText())
            .fixedSize()
        if let onToggleMeterStyle {
            Button(action: onToggleMeterStyle) { text }
                .buttonStyle(.plain)
                .hoverTooltip(valueTooltip)
        } else {
            text
        }
    }

    /// Blank when there's no reset, so the row's bar keeps the same length as its neighbours.
    @ViewBuilder
    private func resetText(_ reset: String?, isUsedUp: Bool) -> some View {
        let text = Text(reset ?? "")
            .font(Self.resetFont)
            .foregroundStyle(Self.amountStyle(isUsedUp ? .critical : .normal))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
        if reset != nil, let onToggleResetDisplay {
            Button(action: onToggleResetDisplay) { text }
                .buttonStyle(.plain)
                .hoverTooltip(resetTooltip)
        } else {
            text
        }
    }
}

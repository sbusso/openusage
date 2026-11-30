import AppKit
import SwiftUI
import XCTest

@testable import OpenUsage

@MainActor
final class UsageTrendViewTests: QuietWindowTestCase {
    func testRangePickerUpdatesTheGraphAndConsumptionTotal() async throws {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let now = Date(timeIntervalSince1970: 1_793_433_600 + 8 * 3600)
        let dates = UsageHistory.dayStarts(0..<30, now: now, calendar: .utc)
        let history = UsageHistory(
            calendar: .utc, asOf: now,
            days: Dictionary(
                uniqueKeysWithValues: dates.enumerated().map { index, date in
                    (date, UsageDay(totals: UsageTotals(values: [.tokens: Double(index + 1)])))
                }))
        let trend = try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
        let (window, host) = show(
            UsageTrendView(trend: trend).padding(14).frame(width: 370).background(Color(nsColor: .windowBackgroundColor)), size: CGSize(width: 370, height: 125)
        )
        defer { window.close() }
        func texts() -> [String] {
            nodes(host).compactMap { $0.value(forKey: "accessibilityValue") as? String }
        }
        try await waitUntil { texts().contains("28 tokens") }
        let thirtyDays = try XCTUnwrap(
            nodes(host).first {
                $0.value(forKey: "accessibilityLabel") as? String == "30 Days"
                    && $0.value(forKey: "accessibilityRole") as? String != NSAccessibility.Role.staticText.rawValue
            })
        thirtyDays.perform(NSSelectorFromString("accessibilityPerformPress"))
        try await waitUntil { texts().contains("465 tokens") }
        if let path = ProcessInfo.processInfo.environment["OPENUSAGE_SCREENSHOT_DIR"] {
            let directory = URL(fileURLWithPath: path, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try pixels(of: host).write(to: directory.appendingPathComponent("usage-history.png"))
        }
    }
    func testMissingDaysLabelTheConsumptionTotalAsPartial() async throws {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        defer { NSApplication.shared.setValue(false, forKey: "accessibilityEnhancedUserInterface") }
        let now = Date(timeIntervalSince1970: 1_793_433_600 + 8 * 3600)
        let dates = UsageHistory.dayStarts(1...6, now: now, calendar: .utc)
        let history = UsageHistory(
            calendar: .utc, asOf: now,
            days: Dictionary(
                uniqueKeysWithValues: dates.map {
                    ($0, UsageDay(totals: UsageTotals(values: [.tokens: 1])))
                }))
        let trend = try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
        let (window, host) = show(UsageTrendView(trend: trend).frame(width: 370))
        defer { window.close() }
        try await waitUntil {
            let texts = self.nodes(host).compactMap { $0.value(forKey: "accessibilityValue") as? String }
            return texts.contains("Partial: 6 tokens") && texts.contains("Daily data: 6 of 7 days reported")
        }
    }

    private func nodes(_ element: Any) -> [NSObject] {
        guard let node = element as? NSObject else { return [] }
        return [node] + (node.value(forKey: "accessibilityChildren") as? [Any] ?? []).flatMap(nodes)
    }

}

import AppKit
import SwiftUI
import XCTest

@testable import OpenUsage

@MainActor
final class ClassicDisplayTests: XCTestCase {
    private func account(_ used: [Double]) -> DashboardAccount {
        let provider = Provider(id: "claude@1", kind: .claude)
        return DashboardAccount(
            provider: provider,
            lines: used.enumerated().map { index, used in
                let data = WidgetData(title: "Limit \(index)", kind: .percent, used: used, limit: 100)
                return DashboardLine(descriptor: WidgetDescriptor(provider: provider, key: data.title, metricLabel: data.title, sample: data), data: data)
            })
    }

    func testSummaryKeepsSavedOrderAndShowsHealthyAndSpentLimits() {
        let account = account([10, 100, 80, 40, 90])
        let content = MenuBarContentBuilder.summary(accounts: [account], pinned: [])
        XCTAssertEqual(content.bars.map(\.fraction), [0.1, 1, 0.8, 0.4])
        XCTAssertFalse(content.isEmpty)
        XCTAssertTrue(content.items.isEmpty, "the summary occupies one icon instead of a text strip")
        XCTAssertTrue(content.accessibilityText.contains("Limit 0 10% used"))

        let pinned = MenuBarContentBuilder.summary(accounts: [account], pinned: [account.lines[3].id, account.lines[0].id])
        XCTAssertEqual(pinned.bars.map(\.fraction), [0.1, 0.4], "pins select bars without changing the saved order")
    }

    func testSummarySkipsMissingReadingsAndUnboundedValuesAndFollowsUsedLeft() {
        let provider = Provider(id: "codex@1", kind: .codex)
        var remaining = WidgetData(title: "Weekly", kind: .percent, used: 35, limit: 100)
        remaining.displayMode = .remaining
        var missing = remaining
        missing.hasData = false
        let balance = WidgetData(title: "Balance", kind: .dollars, used: 12)
        let lines = [missing, balance, remaining].enumerated().map { index, data in
            DashboardLine(descriptor: WidgetDescriptor(provider: provider, key: "\(index)", metricLabel: data.title, sample: data), data: data)
        }
        let content = MenuBarContentBuilder.summary(accounts: [DashboardAccount(provider: provider, lines: lines)], pinned: [])
        XCTAssertEqual(content.bars.map(\.fraction), [0.65])
        XCTAssertTrue(content.accessibilityText.contains("65% left"))
        XCTAssertTrue(MenuBarContentBuilder.summary(accounts: [], pinned: []).isEmpty)
    }

    func testDisplayChoicesSurviveRelaunch() {
        let defaults = isolatedDefaults()
        let store = WidgetDataStore.forTesting([], defaults: defaults)
        XCTAssertEqual(store.dashboardStyle, .compact)
        XCTAssertEqual(store.menuBarLimit, .upToThree)
        store.dashboardStyle = .classic
        store.menuBarLimit = .summaryBars
        let relaunched = WidgetDataStore.forTesting([], defaults: defaults)
        XCTAssertEqual(relaunched.dashboardStyle, .classic)
        XCTAssertEqual(relaunched.menuBarLimit, .summaryBars)
    }

    func testSummaryRendersAtIconSizeAndPreservesTheUpdateIndicator() throws {
        let content = MenuBarContentBuilder.summary(accounts: [account([10, 40, 60, 90])], pinned: [])
        let plain = try XCTUnwrap(MenuBarStripRenderer.image(for: content))
        XCTAssertTrue(plain.isTemplate)
        XCTAssertLessThanOrEqual(plain.size.width, 18)
        XCTAssertLessThanOrEqual(plain.size.height, 18)
        XCTAssertEqual(plain.accessibilityDescription, content.accessibilityText)
        var updated = content
        updated.updateAvailable = true
        XCTAssertGreaterThan(try XCTUnwrap(MenuBarStripRenderer.image(for: updated)).size.width, plain.size.width)
    }

    func testClassicLayoutGivesTheBarItsOwnLine() throws {
        let model = DashboardRowModel(
            label: "Weekly", mark: .bar(fill: 0.65, severity: .normal, value: "65%", reset: "4d 17h"),
            paceMark: 0.8, paceSeverity: .critical, paceNote: "Limit in 2d 8h"
        )
        func render(_ style: DashboardStyle) throws -> CGImage {
            let renderer = ImageRenderer(
                content: DashboardMetricRow(model: model, style: style, classicAmountWord: "left")
                    .padding(14)
                    .frame(width: 370)
                    .environment(\.drawsLevelsAsShapes, true)
                    .environment(\.colorScheme, .light)
                    .background(Color(nsColor: .windowBackgroundColor)))
            renderer.scale = 2
            return try XCTUnwrap(renderer.cgImage)
        }
        let compact = try render(.compact)
        let classic = try render(.classic)
        XCTAssertEqual(classic.width, compact.width)
        XCTAssertGreaterThan(classic.height, compact.height + 40)
        if let path = ProcessInfo.processInfo.environment["OPENUSAGE_SCREENSHOT_DIR"] {
            let directory = URL(fileURLWithPath: path, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for (name, image) in [("classic", classic), ("compact", compact)] {
                let png = try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
                try png.write(to: directory.appendingPathComponent("\(name).png"))
            }
        }
    }
}

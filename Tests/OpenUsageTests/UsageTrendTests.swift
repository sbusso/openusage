import XCTest

@testable import OpenUsage

final class UsageTrendTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_793_433_600 + 8 * 3600)

    private func history() -> UsageHistory {
        let dates = UsageHistory.dayStarts(0..<31, now: now, calendar: .utc)
        return UsageHistory(
            calendar: .utc, asOf: now,
            days: Dictionary(
                uniqueKeysWithValues: dates.enumerated().map { offset, date in
                    (date, UsageDay(totals: UsageTotals(values: [.tokens: Double(offset + 1)])))
                }))
    }

    func testSevenAndThirtyDayViewsUseTheSameChronologicalProviderDays() throws {
        let history = history()
        let trend = try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
        XCTAssertEqual(trend.points.count, 30)
        XCTAssertEqual(trend.points.last?.date, history.calendar.startOfDay(for: now))
        XCTAssertEqual(trend.points(inLast: 7).compactMap(\.value), [7, 6, 5, 4, 3, 2, 1])
        XCTAssertEqual(trend.total(inLast: 7), 28)
        XCTAssertEqual(trend.total(inLast: 30), 465)
        XCTAssertEqual(trend.points(inLast: 0), [])
        XCTAssertNil(trend.total(inLast: 0))
    }

    func testMissingReadingsStayGapsWhileReportedZeroStaysZero() throws {
        var history = history()
        let dates = UsageHistory.dayStarts(0..<30, now: now, calendar: .utc)
        history.days[dates[0]] = UsageDay(totals: .zero([.tokens]))
        history.days[dates[1]] = nil
        history.days[dates[2]] = UsageDay(totals: UsageTotals())
        let trend = try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
        XCTAssertEqual(trend.points.last?.value, 0)
        XCTAssertEqual(trend.points(inLast: 7).filter { $0.value == nil }.count, 2)
        XCTAssertEqual(trend.total(inLast: 7), 22)
    }

    func testPriorDaysExcludeTodayAndFullReportedTotalWinsOnlyForItsOwnWindow() throws {
        var history = history()
        history.reported[.priorDays(30)] = UsageTotals(values: [.tokens: 900])
        let trend = try XCTUnwrap(UsageTrend(window: .priorDays(30), preferred: [.tokens], history: history))
        XCTAssertEqual(trend.points.last?.value, 2)
        XCTAssertEqual(trend.total(inLast: 7), 35)
        XCTAssertEqual(trend.total(inLast: 30), 900)
    }

    func testUsesReportedTurnsWhenTokensAreNotAvailableAndNeverCreatesHistoryFromAggregatesAlone() throws {
        var history = history()
        history.days = history.days.mapValues { _ in UsageDay(totals: UsageTotals(values: [.turns: 1])) }
        let trend = try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
        XCTAssertEqual(trend.measure, .turns)
        XCTAssertEqual(trend.reading(7), "7 turns")
        history.days = [:]
        history.reported[.lastDays(30)] = UsageTotals(values: [.tokens: 123])
        XCTAssertNil(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history))
    }

    func testTrendSurvivesSnapshotCachingAndOlderSnapshotsStillLoad() throws {
        var snapshot = ProviderSnapshot(providerID: "codex@1", displayName: "ChatGPT", lines: [])
        snapshot.usageTrends = ["last30": try XCTUnwrap(UsageTrend(window: .lastDays(30), preferred: [.tokens], history: history()))]
        let encoded = try JSONEncoder().encode(snapshot)
        XCTAssertEqual(try JSONDecoder().decode(ProviderSnapshot.self, from: encoded), snapshot)
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        old["usageTrends"] = nil
        let restored = try JSONDecoder().decode(ProviderSnapshot.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(restored.usageTrends)
        XCTAssertEqual(restored.providerID, snapshot.providerID)
    }
}

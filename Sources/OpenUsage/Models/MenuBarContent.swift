import Foundation

struct MenuBarContent: Equatable {
    struct Item: Equatable, Identifiable {
        let id: String
        let provider: Provider
        let label: String
        let shortLabel: String
        let value: String
    }

    struct Bar: Equatable {
        let label: String
        let fraction: Double
    }

    let items: [Item]
    var bars: [Bar] = []
    var overflow = 0
    var updateAvailable = false

    var isEmpty: Bool { items.isEmpty && bars.isEmpty }

    var accessibilityText: String {
        let shown = items.map { "\($0.provider.fullName) \($0.label) \($0.value)" }
        let more = overflow > 0 ? ["\(overflow) more"] : []
        let update = updateAvailable ? ["Update available"] : []
        return (shown + bars.map(\.label) + more + update).joined(separator: "; ")
    }
}

@MainActor
enum MenuBarContentBuilder {
    private static let genericWords: Set<String> = ["models", "bot", "usage"]

    /// Only what's running out, or with `alwaysShows` every section of the Priority tab in its order, top to bottom.
    static func build(board: PriorityBoard, limit: MenuBarLimit, alwaysShows: Bool = false) -> MenuBarContent {
        guard limit != .iconOnly else { return MenuBarContent(items: []) }
        let counted = alwaysShows
            ? board.pinned.map { ($0.provider, $0.line) } + (board.attention + board.useItOrLoseIt).map { ($0.provider, $0.line) }
            : board.runningOut.map { ($0.provider, $0.line) }
        let usedUp = alwaysShows ? board.usedUp.map { ($0.provider, $0.line) } : []
        let shown = (counted + usedUp).prefix(limit.count).map { provider, line in
            let label = line.data.title
            return MenuBarContent.Item(
                id: line.id,
                provider: provider,
                label: label,
                shortLabel: shortLabel(label),
                value: line.data.menuBarValue
            )
        }
        return MenuBarContent(items: shown, overflow: max(0, counted.count - shown.count))
    }

    /// Summary bars keep the saved order rather than changing position with urgency.
    /// With no bounded pins, show the first four visible limits so the icon works before pinning.
    static func summary(accounts: [DashboardAccount], pinned: Set<String>) -> MenuBarContent {
        let bounded = accounts.flatMap { account in
            account.lines.filter { $0.data.hasData && $0.data.isBounded }.map { (account.provider, $0) }
        }
        let pins = bounded.filter { _, line in line.metricIDs.contains(where: pinned.contains) }
        let bars = (pins.isEmpty ? bounded : pins).prefix(4).map { provider, line in
            MenuBarContent.Bar(
                label: "\(provider.fullName) \(line.data.title) \(line.data.amountText)",
                fraction: line.data.fraction
            )
        }
        return MenuBarContent(items: [], bars: bars)
    }

    static func shortLabel(_ label: String) -> String {
        var words = label.split(separator: " ")
        guard words.count > 1, let last = words.last, genericWords.contains(last.lowercased()) else { return label }
        words.removeLast()
        return words.joined(separator: " ")
    }
}

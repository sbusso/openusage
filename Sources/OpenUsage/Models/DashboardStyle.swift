import Foundation

enum DashboardStyle: String, CaseIterable {
    case compact
    case classic

    var label: String {
        switch self {
        case .compact: "Compact (0.8)"
        case .classic: "Classic (0.7)"
        }
    }
}

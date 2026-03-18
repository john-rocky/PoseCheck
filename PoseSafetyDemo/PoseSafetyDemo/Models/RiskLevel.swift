import SwiftUI
import UIKit

enum RiskLevel: String, CaseIterable {
    case safe = "SAFE"
    case caution = "CAUTION"
    case danger = "POSE DANGER"

    var color: Color {
        switch self {
        case .safe: return Color(red: 0, green: 0.784, blue: 0.325) // #00C853
        case .caution: return Color(red: 1, green: 0.839, blue: 0) // #FFD600
        case .danger: return Color(red: 1, green: 0.09, blue: 0.267) // #FF1744
        }
    }

    var uiColor: UIColor {
        switch self {
        case .safe: return UIColor(red: 0, green: 0.784, blue: 0.325, alpha: 1)
        case .caution: return UIColor(red: 1, green: 0.839, blue: 0, alpha: 1)
        case .danger: return UIColor(red: 1, green: 0.09, blue: 0.267, alpha: 1)
        }
    }
}

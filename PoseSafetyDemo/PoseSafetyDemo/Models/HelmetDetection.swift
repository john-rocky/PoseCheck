import Foundation

enum HelmetClass: Int, CaseIterable {
    case head = 0
    case helmet = 1
    case person = 2

    var label: String {
        switch self {
        case .head: return "HEAD"
        case .helmet: return "HELMET"
        case .person: return "PERSON"
        }
    }
}

struct HelmetDetectionBox {
    let classLabel: HelmetClass
    let confidence: Float
    let boundingBox: CGRect // Vision coordinates (bottom-left origin, 0-1)
}

enum HelmetStatus: Equatable {
    case wearing
    case notWearing
    case unknown

    var displayText: String {
        switch self {
        case .wearing: return "HELMET OK"
        case .notWearing: return "NO HELMET"
        case .unknown: return ""
        }
    }
}

struct HelmetDetectionResult {
    let boxes: [HelmetDetectionBox]
    let overallStatus: HelmetStatus
}

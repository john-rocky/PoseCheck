import Foundation
import AVFoundation

enum CoordinateConverter {
    /// Convert Vision normalized coordinates (bottom-left origin, 0-1) to screen coordinates,
    /// accounting for resizeAspectFill cropping.
    static func convertToScreen(point: CGPoint, viewSize: CGSize, videoDimensions: CGSize) -> CGPoint {
        // Vision: bottom-left origin → flip Y to top-left origin
        let normalizedX = point.x
        let normalizedY = 1 - point.y

        guard videoDimensions.width > 0, videoDimensions.height > 0 else {
            // Fallback: simple mapping
            return CGPoint(x: normalizedX * viewSize.width, y: normalizedY * viewSize.height)
        }

        let videoAspect = videoDimensions.width / videoDimensions.height
        let viewAspect = viewSize.width / viewSize.height

        let scaledWidth: CGFloat
        let scaledHeight: CGFloat

        if videoAspect > viewAspect {
            // Video is relatively wider → scale to match height, sides cropped
            scaledHeight = viewSize.height
            scaledWidth = viewSize.height * videoAspect
        } else {
            // Video is relatively taller → scale to match width, top/bottom cropped
            scaledWidth = viewSize.width
            scaledHeight = viewSize.width / videoAspect
        }

        let offsetX = (scaledWidth - viewSize.width) / 2
        let offsetY = (scaledHeight - viewSize.height) / 2

        let x = normalizedX * scaledWidth - offsetX
        let y = normalizedY * scaledHeight - offsetY

        return CGPoint(x: x, y: y)
    }

    /// Convert all joint positions to screen coordinates
    static func convertJointsToScreen(_ joints: JointPositions, viewSize: CGSize, videoDimensions: CGSize) -> [String: CGPoint] {
        var screen: [String: CGPoint] = [:]

        if let p = joints.rightEar { screen["rightEar"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.leftEar { screen["leftEar"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.rightShoulder { screen["rightShoulder"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.leftShoulder { screen["leftShoulder"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.rightHip { screen["rightHip"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.leftHip { screen["leftHip"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.rightKnee { screen["rightKnee"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.leftKnee { screen["leftKnee"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.rightAnkle { screen["rightAnkle"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }
        if let p = joints.leftAnkle { screen["leftAnkle"] = convertToScreen(point: p, viewSize: viewSize, videoDimensions: videoDimensions) }

        return screen
    }

    /// Convert Vision bounding box (bottom-left origin, 0-1) to screen coordinates
    static func convertBBoxToScreen(bbox: CGRect, viewSize: CGSize, videoDimensions: CGSize) -> CGRect {
        let bottomLeft = CGPoint(x: bbox.minX, y: bbox.minY)
        let topRight = CGPoint(x: bbox.maxX, y: bbox.maxY)

        let screenBL = convertToScreen(point: bottomLeft, viewSize: viewSize, videoDimensions: videoDimensions)
        let screenTR = convertToScreen(point: topRight, viewSize: viewSize, videoDimensions: videoDimensions)

        return CGRect(
            x: min(screenBL.x, screenTR.x),
            y: min(screenBL.y, screenTR.y),
            width: abs(screenTR.x - screenBL.x),
            height: abs(screenTR.y - screenBL.y)
        )
    }

    /// Get the best (midpoint or available) screen position for a joint pair
    static func bestScreenPoint(right: String, left: String, from screenPositions: [String: CGPoint]) -> CGPoint? {
        if let r = screenPositions[right], let l = screenPositions[left] {
            return CGPoint(x: (r.x + l.x) / 2, y: (r.y + l.y) / 2)
        }
        return screenPositions[right] ?? screenPositions[left]
    }
}

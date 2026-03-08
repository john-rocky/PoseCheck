import SwiftUI

struct SkeletonOverlayView: View {
    let joints: JointPositions
    let angles: PoseAngles
    let viewSize: CGSize
    let videoDimensions: CGSize

    private let lineWidth: CGFloat = 4
    private let jointRadius: CGFloat = 5
    private let alpha: CGFloat = 0.85

    private var screenPositions: [String: CGPoint] {
        CoordinateConverter.convertJointsToScreen(joints, viewSize: viewSize, videoDimensions: videoDimensions)
    }

    var body: some View {
        Canvas { context, size in
            let sp = screenPositions

            // Draw bone connections
            drawBones(context: &context, sp: sp)

            // Draw joint circles
            drawJoints(context: &context, sp: sp)

            // Draw angle labels near joints
            drawAngleLabels(context: &context, sp: sp)
        }
        .allowsHitTesting(false)
    }

    private func drawBones(context: inout GraphicsContext, sp: [String: CGPoint]) {
        let hipColor = angles.hipRisk.color.opacity(alpha)
        let neckColor = angles.neckRisk.color.opacity(alpha)
        let kneeColor: Color = {
            guard let knee = angles.kneeFlexion else { return .green.opacity(alpha) }
            return knee >= 30 ? RiskLevel.caution.color.opacity(alpha) : RiskLevel.safe.color.opacity(alpha)
        }()

        // Neck lines (ear -> shoulder)
        drawLine(context: &context, from: sp["rightEar"], to: sp["rightShoulder"], color: neckColor)
        drawLine(context: &context, from: sp["leftEar"], to: sp["leftShoulder"], color: neckColor)

        // Torso lines (shoulder -> hip) - hip risk color
        drawLine(context: &context, from: sp["rightShoulder"], to: sp["rightHip"], color: hipColor)
        drawLine(context: &context, from: sp["leftShoulder"], to: sp["leftHip"], color: hipColor)

        // Shoulder line
        drawLine(context: &context, from: sp["rightShoulder"], to: sp["leftShoulder"], color: hipColor)

        // Hip line
        drawLine(context: &context, from: sp["rightHip"], to: sp["leftHip"], color: hipColor)

        // Leg lines (hip -> knee -> ankle) - knee color
        drawLine(context: &context, from: sp["rightHip"], to: sp["rightKnee"], color: kneeColor)
        drawLine(context: &context, from: sp["leftHip"], to: sp["leftKnee"], color: kneeColor)
        drawLine(context: &context, from: sp["rightKnee"], to: sp["rightAnkle"], color: kneeColor)
        drawLine(context: &context, from: sp["leftKnee"], to: sp["leftAnkle"], color: kneeColor)
    }

    private func drawLine(context: inout GraphicsContext, from: CGPoint?, to: CGPoint?, color: Color) {
        guard let from, let to else { return }
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        context.stroke(path, with: .color(color), lineWidth: lineWidth)
    }

    private func drawJoints(context: inout GraphicsContext, sp: [String: CGPoint]) {
        let allKeys = ["rightEar", "leftEar", "rightShoulder", "leftShoulder",
                       "rightHip", "leftHip", "rightKnee", "leftKnee",
                       "rightAnkle", "leftAnkle"]

        for key in allKeys {
            guard let point = sp[key] else { continue }
            let color = colorForJoint(key)
            let rect = CGRect(
                x: point.x - jointRadius,
                y: point.y - jointRadius,
                width: jointRadius * 2,
                height: jointRadius * 2
            )
            context.fill(Path(ellipseIn: rect), with: .color(color.opacity(alpha)))
        }
    }

    private func colorForJoint(_ key: String) -> Color {
        if key.contains("Ear") { return angles.neckRisk.color }
        if key.contains("Shoulder") { return angles.hipRisk.color }
        if key.contains("Hip") { return angles.hipRisk.color }
        if key.contains("Knee") || key.contains("Ankle") {
            guard let knee = angles.kneeFlexion else { return .green }
            return knee >= 30 ? RiskLevel.caution.color : RiskLevel.safe.color
        }
        return .white
    }

    private func drawAngleLabels(context: inout GraphicsContext, sp: [String: CGPoint]) {
        // Hip angle label
        if let hipAngle = angles.hipFlexion,
           let pos = CoordinateConverter.bestScreenPoint(right: "rightHip", left: "leftHip", from: sp) {
            drawAngleTag(
                context: &context,
                text: "\(Int(hipAngle))°",
                at: CGPoint(x: pos.x + 30, y: pos.y),
                color: angles.hipRisk.color
            )
        }

        // Knee angle label
        if let kneeAngle = angles.kneeFlexion,
           let pos = CoordinateConverter.bestScreenPoint(right: "rightKnee", left: "leftKnee", from: sp) {
            let kneeColor: Color = kneeAngle >= 30 ? RiskLevel.caution.color : RiskLevel.safe.color
            drawAngleTag(
                context: &context,
                text: "\(Int(kneeAngle))°",
                at: CGPoint(x: pos.x + 30, y: pos.y),
                color: kneeColor
            )
        }

        // Neck angle label
        if let neckAngle = angles.neckForward,
           let pos = CoordinateConverter.bestScreenPoint(right: "rightEar", left: "leftEar", from: sp) {
            drawAngleTag(
                context: &context,
                text: "\(Int(neckAngle))°",
                at: CGPoint(x: pos.x + 25, y: pos.y),
                color: angles.neckRisk.color
            )
        }
    }

    private func drawAngleTag(context: inout GraphicsContext, text: String, at point: CGPoint, color: Color) {
        let textObj = Text(text)
            .font(.system(size: 16, weight: .bold, design: .monospaced))
            .foregroundColor(color)

        let resolved = context.resolve(textObj)
        let textSize = resolved.measure(in: CGSize(width: 100, height: 40))

        let padding: CGFloat = 4
        let bgRect = CGRect(
            x: point.x - padding,
            y: point.y - textSize.height / 2 - padding,
            width: textSize.width + padding * 2,
            height: textSize.height + padding * 2
        )
        let bgPath = Path(roundedRect: bgRect, cornerRadius: 4)
        context.fill(bgPath, with: .color(.black.opacity(0.6)))
        context.draw(resolved, at: CGPoint(x: point.x + textSize.width / 2, y: point.y))
    }
}

import SwiftUI

struct HelmetOverlayView: View {
    let boxes: [HelmetDetectionBox]
    let viewSize: CGSize
    let videoDimensions: CGSize

    private let boxLineWidth: CGFloat = 2.5
    private let labelFontSize: CGFloat = 14
    private let labelPadding: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            for box in boxes {
                // Skip person class to reduce clutter
                guard box.classLabel != .person else { continue }

                let screenRect = CoordinateConverter.convertBBoxToScreen(
                    bbox: box.boundingBox,
                    viewSize: viewSize,
                    videoDimensions: videoDimensions
                )

                let color: Color
                let labelText: String

                switch box.classLabel {
                case .head:
                    color = RiskLevel.danger.color
                    labelText = "NO HELMET"
                case .helmet:
                    color = RiskLevel.safe.color
                    labelText = "HELMET"
                case .person:
                    continue
                }

                // Draw bounding box
                let boxPath = Path(roundedRect: screenRect, cornerRadius: 6)
                context.stroke(boxPath, with: .color(color.opacity(0.9)), lineWidth: boxLineWidth)

                // Semi-transparent fill
                context.fill(boxPath, with: .color(color.opacity(0.1)))

                // Draw label above the box
                let label = Text(labelText)
                    .font(.system(size: labelFontSize, weight: .bold))
                    .foregroundColor(.white)

                let resolved = context.resolve(label)
                let textSize = resolved.measure(in: CGSize(width: 200, height: 40))

                let bgRect = CGRect(
                    x: screenRect.minX,
                    y: screenRect.minY - textSize.height - labelPadding * 2 - 2,
                    width: textSize.width + labelPadding * 2,
                    height: textSize.height + labelPadding * 2
                )

                let bgPath = Path(roundedRect: bgRect, cornerRadius: 4)
                context.fill(bgPath, with: .color(color.opacity(0.85)))

                context.draw(
                    resolved,
                    at: CGPoint(
                        x: bgRect.midX,
                        y: bgRect.midY
                    )
                )
            }
        }
        .allowsHitTesting(false)
    }
}

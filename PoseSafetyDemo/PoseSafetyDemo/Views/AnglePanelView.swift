import SwiftUI

struct AnglePanelView: View {
    let angles: PoseAngles
    var helmetStatus: HelmetStatus = .unknown

    var body: some View {
        VStack(spacing: 0) {
            if helmetStatus != .unknown {
                HStack(spacing: 8) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 14))
                        .foregroundColor(helmetStatus == .wearing ? RiskLevel.safe.color : RiskLevel.danger.color)
                    Text("HEAD PROTECTION")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                    Spacer()
                    Text(helmetStatus.displayText)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundColor(helmetStatus == .wearing ? RiskLevel.safe.color : RiskLevel.danger.color)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)

                Divider()
                    .background(.white.opacity(0.2))
                    .padding(.horizontal, 12)
            }

            HStack(spacing: 24) {
                angleItem(
                    icon: "figure.walk",
                    label: "HIP",
                    value: angles.hipFlexion,
                    color: angles.hipRisk.color
                )
                angleItem(
                    icon: "figure.stand",
                    label: "KNEE",
                    value: angles.kneeFlexion,
                    color: kneeColor
                )
                angleItem(
                    icon: "person.bust",
                    label: "NECK",
                    value: angles.neckForward,
                    color: angles.neckRisk.color
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.ultraThinMaterial)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.black.opacity(0.7))
                )
        )
    }

    private var kneeColor: Color {
        guard let knee = angles.kneeFlexion else { return .green }
        return knee >= 30 ? RiskLevel.caution.color : RiskLevel.safe.color
    }

    private func angleItem(icon: String, label: String, value: CGFloat?, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
            if let value {
                Text("\(Int(value))°")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
            } else {
                Text("--°")
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundColor(.gray)
            }
        }
    }
}

import SwiftUI

struct RiskBadgeView: View {
    let riskLevel: RiskLevel
    var helmetStatus: HelmetStatus = .unknown
    @State private var poseBounce: CGFloat = 1.0
    @State private var helmetBounce: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 6) {
            badgeLabel(
                text: riskLevel.rawValue,
                color: riskLevel.color
            )
            .scaleEffect(poseBounce)
            .onChange(of: riskLevel) { oldValue, newValue in
                if oldValue != newValue {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        poseBounce = 1.2
                    }
                    withAnimation(.easeInOut(duration: 0.15).delay(0.15)) {
                        poseBounce = 1.0
                    }
                }
            }

            if helmetStatus != .unknown {
                badgeLabel(
                    text: helmetStatus == .notWearing ? "NO HELMET" : "HELMET OK",
                    color: helmetStatus == .notWearing ? RiskLevel.danger.color : RiskLevel.safe.color
                )
                .scaleEffect(helmetBounce)
                .transition(.scale.combined(with: .opacity))
                .onChange(of: helmetStatus) { oldValue, newValue in
                    if oldValue != newValue {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            helmetBounce = 1.2
                        }
                        withAnimation(.easeInOut(duration: 0.15).delay(0.15)) {
                            helmetBounce = 1.0
                        }
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: helmetStatus)
    }

    private func badgeLabel(text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 24, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(color.opacity(0.9))
            )
    }
}

import SwiftUI

struct RiskBadgeView: View {
    let riskLevel: RiskLevel
    @State private var bounceScale: CGFloat = 1.0
    @State private var previousLevel: RiskLevel = .safe

    var body: some View {
        Text(riskLevel.rawValue)
            .font(.system(size: 24, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(riskLevel.color.opacity(0.9))
            )
            .scaleEffect(bounceScale)
            .onChange(of: riskLevel) { oldValue, newValue in
                if oldValue != newValue {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        bounceScale = 1.2
                    }
                    withAnimation(.easeInOut(duration: 0.15).delay(0.15)) {
                        bounceScale = 1.0
                    }
                }
            }
    }
}

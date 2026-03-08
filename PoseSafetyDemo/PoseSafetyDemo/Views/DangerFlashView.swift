import SwiftUI
import UIKit

struct DangerFlashView: View {
    let isTriggered: Bool
    @State private var flashOpacity: CGFloat = 0

    var body: some View {
        Color.red
            .opacity(flashOpacity)
            .allowsHitTesting(false)
            .ignoresSafeArea()
            .onChange(of: isTriggered) { _, newValue in
                if newValue {
                    triggerFlash()
                }
            }
    }

    private func triggerFlash() {
        // Haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.impactOccurred()

        // Flash animation
        withAnimation(.easeIn(duration: 0.2)) {
            flashOpacity = 0.3
        }
        withAnimation(.easeOut(duration: 0.2).delay(0.2)) {
            flashOpacity = 0
        }
    }
}

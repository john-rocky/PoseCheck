import SwiftUI

struct ContentView: View {
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var poseDetector = PoseDetector()

    @State private var dangerTriggered = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Camera preview (full screen)
                CameraPreviewView(session: cameraManager.captureSession)

                // Skeleton overlay
                if let result = poseDetector.detectionResult {
                    SkeletonOverlayView(
                        joints: result.joints,
                        angles: result.angles,
                        viewSize: geometry.size,
                        videoDimensions: cameraManager.videoDimensions
                    )
                }

                // Danger flash overlay
                DangerFlashView(isTriggered: dangerTriggered)

                // UI overlay
                VStack {
                    // Risk badge at top
                    RiskBadgeView(riskLevel: poseDetector.currentRiskLevel)
                        .padding(.top, geometry.safeAreaInsets.top + 8)

                    Spacer()

                    // Angle panel at bottom
                    if let result = poseDetector.detectionResult {
                        AnglePanelView(angles: result.angles)
                            .padding(.bottom, geometry.safeAreaInsets.bottom + 8)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .onAppear {
            cameraManager.configure()
            cameraManager.onFrameCaptured = { [weak poseDetector] buffer in
                poseDetector?.processFrame(buffer)
            }
        }
        .onChange(of: poseDetector.currentRiskLevel) { oldValue, newValue in
            // Trigger danger flash only on transition to danger
            if newValue == .danger && oldValue != .danger {
                dangerTriggered = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    dangerTriggered = false
                }
            }
        }
        .alert("カメラへのアクセス", isPresented: $cameraManager.permissionDenied) {
            Button("設定を開く") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("姿勢判定にはカメラへのアクセスが必要です。設定からカメラの使用を許可してください。")
        }
    }
}

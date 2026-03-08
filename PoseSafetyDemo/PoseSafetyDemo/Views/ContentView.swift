import SwiftUI

struct ContentView: View {
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var poseDetector = PoseDetector()

    @State private var dangerTriggered = false

    var body: some View {
        ZStack {
            // Full-screen layers (camera, skeleton, flash)
            GeometryReader { geometry in
                ZStack {
                    CameraPreviewView(session: cameraManager.captureSession)

                    if let result = poseDetector.detectionResult {
                        SkeletonOverlayView(
                            joints: result.joints,
                            angles: result.angles,
                            viewSize: geometry.size,
                            videoDimensions: cameraManager.videoDimensions
                        )
                    }

                    DangerFlashView(isTriggered: dangerTriggered)
                }
            }
            .ignoresSafeArea()

            // UI overlay (respects safe area)
            VStack {
                RiskBadgeView(riskLevel: poseDetector.currentRiskLevel)
                    .padding(.top, 8)

                Spacer()

                if let result = poseDetector.detectionResult {
                    AnglePanelView(angles: result.angles)
                        .padding(.bottom, 8)
                }
            }
        }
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

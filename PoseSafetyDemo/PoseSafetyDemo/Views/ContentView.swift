import SwiftUI

struct ContentView: View {
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var poseDetector = PoseDetector()
    @StateObject private var helmetDetector = HelmetDetector()

    @State private var dangerTriggered = false

    var body: some View {
        ZStack {
            // Full-screen layers (camera, skeleton, helmet boxes, flash)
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

                    if let helmetResult = helmetDetector.detectionResult {
                        HelmetOverlayView(
                            boxes: helmetResult.boxes,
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
                RiskBadgeView(
                    riskLevel: poseDetector.currentRiskLevel,
                    helmetStatus: helmetDetector.currentStatus
                )
                .padding(.top, 8)

                Spacer()

                if let result = poseDetector.detectionResult {
                    AnglePanelView(
                        angles: result.angles,
                        helmetStatus: helmetDetector.currentStatus
                    )
                    .padding(.bottom, 8)
                }
            }
        }
        .onAppear {
            cameraManager.configure()
            cameraManager.onFrameCaptured = { [weak poseDetector, weak helmetDetector] buffer in
                poseDetector?.processFrame(buffer)
                helmetDetector?.processFrame(buffer)
            }
        }
        .onChange(of: poseDetector.currentRiskLevel) { oldValue, newValue in
            if newValue == .danger && oldValue != .danger {
                dangerTriggered = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    dangerTriggered = false
                }
            }
            updateAlertSound()
        }
        .onChange(of: helmetDetector.currentStatus) { oldValue, newValue in
            if newValue == .notWearing && oldValue != .notWearing {
                dangerTriggered = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    dangerTriggered = false
                }
            }
            updateAlertSound()
        }
        .onDisappear {
            AlertSoundManager.shared.stop()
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

    private func updateAlertSound() {
        let shouldAlert = poseDetector.currentRiskLevel == .danger
            || helmetDetector.currentStatus == .notWearing
        if shouldAlert {
            AlertSoundManager.shared.start()
        } else {
            AlertSoundManager.shared.stop()
        }
    }
}

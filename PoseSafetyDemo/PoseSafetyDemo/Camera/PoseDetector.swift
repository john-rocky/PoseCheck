import Vision
import CoreMedia
import Combine

struct PoseDetectionResult {
    let angles: PoseAngles
    let joints: JointPositions
    let overallRisk: RiskLevel
}

final class PoseDetector: ObservableObject {
    @Published var detectionResult: PoseDetectionResult?
    @Published var previousRiskLevel: RiskLevel = .safe
    @Published var currentRiskLevel: RiskLevel = .safe

    private let poseAnalyzer = PoseAnalyzer()
    private var lastProcessTime: CFAbsoluteTime = 0
    private let minInterval: CFAbsoluteTime = 1.0 / 15.0 // 15fps max

    // Hysteresis
    private var levelDowngradeTimer: Timer?
    private var pendingDowngrade: RiskLevel?

    func processFrame(_ sampleBuffer: CMSampleBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastProcessTime >= minInterval else { return }
        lastProcessTime = now

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])

        do {
            try handler.perform([request])
        } catch {
            return
        }

        guard let observation = request.results?.first else {
            DispatchQueue.main.async { [weak self] in
                self?.detectionResult = nil
            }
            return
        }

        guard let (angles, joints) = poseAnalyzer.analyze(observation: observation) else {
            DispatchQueue.main.async { [weak self] in
                self?.detectionResult = nil
            }
            return
        }

        let newRisk = angles.overallRisk

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            self.detectionResult = PoseDetectionResult(
                angles: angles,
                joints: joints,
                overallRisk: newRisk
            )

            self.applyHysteresis(newRisk: newRisk)
        }
    }

    func reset() {
        poseAnalyzer.reset()
        detectionResult = nil
        currentRiskLevel = .safe
        previousRiskLevel = .safe
        levelDowngradeTimer?.invalidate()
        levelDowngradeTimer = nil
    }

    // MARK: - Hysteresis

    private func applyHysteresis(newRisk: RiskLevel) {
        let currentOrdinal = ordinal(currentRiskLevel)
        let newOrdinal = ordinal(newRisk)

        if newOrdinal > currentOrdinal {
            // Level going up (more dangerous) -> immediate
            levelDowngradeTimer?.invalidate()
            levelDowngradeTimer = nil
            pendingDowngrade = nil
            previousRiskLevel = currentRiskLevel
            currentRiskLevel = newRisk
        } else if newOrdinal < currentOrdinal {
            // Level going down (safer) -> delay 0.5s
            if pendingDowngrade != newRisk {
                pendingDowngrade = newRisk
                levelDowngradeTimer?.invalidate()
                levelDowngradeTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.previousRiskLevel = self.currentRiskLevel
                    self.currentRiskLevel = newRisk
                    self.pendingDowngrade = nil
                }
            }
        }
    }

    private func ordinal(_ level: RiskLevel) -> Int {
        switch level {
        case .safe: return 0
        case .caution: return 1
        case .danger: return 2
        }
    }
}

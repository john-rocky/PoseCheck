import Vision
import CoreML
import CoreMedia
import Combine

final class HelmetDetector: ObservableObject {
    @Published var detectionResult: HelmetDetectionResult?
    @Published var currentStatus: HelmetStatus = .unknown

    private var model: VNCoreMLModel?
    private var lastProcessTime: CFAbsoluteTime = 0
    private let minInterval: CFAbsoluteTime = 1.0 / 15.0 // 15fps max
    private let inferenceQueue = DispatchQueue(label: "com.demo.helmet.inference", qos: .userInitiated)

    // Hysteresis
    private var deescalationTimer: Timer?
    private var pendingStatus: HelmetStatus?
    private let deescalationDelay: TimeInterval = 0.8

    private let confidenceThreshold: Float = 0.5

    init() {
        loadModel()
    }

    private func loadModel() {
        do {
            let config = MLModelConfiguration()
            config.computeUnits = .all
            let helmetModel = try helmet(configuration: config)
            model = try VNCoreMLModel(for: helmetModel.model)
        } catch {
            print("Failed to load helmet model: \(error)")
        }
    }

    func processFrame(_ sampleBuffer: CMSampleBuffer) {
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastProcessTime >= minInterval else { return }
        lastProcessTime = now

        guard let model else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        inferenceQueue.async { [weak self] in
            guard let self else { return }

            let request = VNCoreMLRequest(model: model) { [weak self] request, _ in
                self?.handleResults(request.results)
            }
            request.imageCropAndScaleOption = .scaleFill

            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
            do {
                try handler.perform([request])
            } catch {
                // Silently skip frame on error
            }
        }
    }

    private func handleResults(_ results: [VNObservation]?) {
        guard let observations = results as? [VNRecognizedObjectObservation] else {
            DispatchQueue.main.async { [weak self] in
                self?.detectionResult = nil
                self?.applyStatusHysteresis(.unknown)
            }
            return
        }

        var boxes: [HelmetDetectionBox] = []

        for observation in observations {
            guard let topLabel = observation.labels.first,
                  topLabel.confidence >= confidenceThreshold else { continue }

            let classIndex: Int
            switch topLabel.identifier {
            case "0": classIndex = 0
            case "1": classIndex = 1
            case "2": classIndex = 2
            default:
                // Try matching by common label names
                if topLabel.identifier.lowercased().contains("head") {
                    classIndex = 0
                } else if topLabel.identifier.lowercased().contains("helmet") {
                    classIndex = 1
                } else if topLabel.identifier.lowercased().contains("person") {
                    classIndex = 2
                } else {
                    continue
                }
            }

            guard let helmetClass = HelmetClass(rawValue: classIndex) else { continue }

            boxes.append(HelmetDetectionBox(
                classLabel: helmetClass,
                confidence: topLabel.confidence,
                boundingBox: observation.boundingBox
            ))
        }

        // Determine overall status
        let hasHead = boxes.contains { $0.classLabel == .head }
        let hasHelmet = boxes.contains { $0.classLabel == .helmet }

        let newStatus: HelmetStatus
        if hasHead {
            newStatus = .notWearing
        } else if hasHelmet {
            newStatus = .wearing
        } else {
            newStatus = .unknown
        }

        let result = HelmetDetectionResult(boxes: boxes, overallStatus: newStatus)

        DispatchQueue.main.async { [weak self] in
            self?.detectionResult = result
            self?.applyStatusHysteresis(newStatus)
        }
    }

    // MARK: - Hysteresis

    private func applyStatusHysteresis(_ newStatus: HelmetStatus) {
        if newStatus == .notWearing {
            // Immediate escalation to danger
            deescalationTimer?.invalidate()
            deescalationTimer = nil
            pendingStatus = nil
            currentStatus = .notWearing
        } else if currentStatus == .notWearing && newStatus != .notWearing {
            // De-escalation: delay before clearing danger
            if pendingStatus != newStatus {
                pendingStatus = newStatus
                deescalationTimer?.invalidate()
                deescalationTimer = Timer.scheduledTimer(withTimeInterval: deescalationDelay, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    self.currentStatus = newStatus
                    self.pendingStatus = nil
                }
            }
        } else {
            // Normal update
            deescalationTimer?.invalidate()
            deescalationTimer = nil
            pendingStatus = nil
            currentStatus = newStatus
        }
    }
}

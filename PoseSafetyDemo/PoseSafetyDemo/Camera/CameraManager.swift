import AVFoundation
import UIKit

final class CameraManager: NSObject, ObservableObject {
    let captureSession = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.demo.camera.session")

    var onFrameCaptured: ((CMSampleBuffer) -> Void)?

    @Published var isSessionRunning = false
    @Published var permissionDenied = false
    @Published var videoDimensions: CGSize = .zero

    func configure() {
        checkPermission { [weak self] granted in
            guard granted else {
                DispatchQueue.main.async {
                    self?.permissionDenied = true
                }
                return
            }
            self?.setupSession()
        }
    }

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self, !self.captureSession.isRunning else { return }
            self.captureSession.startRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = true
            }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = false
            }
        }
    }

    // MARK: - Private

    private func checkPermission(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                completion(granted)
            }
        default:
            completion(false)
        }
    }

    private func setupSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            self.captureSession.beginConfiguration()
            self.captureSession.sessionPreset = .high

            // Add video input
            guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: camera),
                  self.captureSession.canAddInput(input) else {
                self.captureSession.commitConfiguration()
                return
            }
            self.captureSession.addInput(input)

            // Add video output
            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            self.videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "com.demo.camera.video"))

            guard self.captureSession.canAddOutput(self.videoOutput) else {
                self.captureSession.commitConfiguration()
                return
            }
            self.captureSession.addOutput(self.videoOutput)

            // Set video orientation
            if let connection = self.videoOutput.connection(with: .video) {
                connection.videoRotationAngle = 90
            }

            // Get video dimensions (rotated to portrait)
            if let formatDesc = camera.activeFormat.formatDescription as CMFormatDescription? {
                let dims = CMVideoFormatDescriptionGetDimensions(formatDesc)
                // After 90° rotation: width and height swap
                let portraitSize = CGSize(width: CGFloat(dims.height), height: CGFloat(dims.width))
                DispatchQueue.main.async {
                    self.videoDimensions = portraitSize
                }
            }

            self.captureSession.commitConfiguration()
            self.startSession()
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onFrameCaptured?(sampleBuffer)
    }
}

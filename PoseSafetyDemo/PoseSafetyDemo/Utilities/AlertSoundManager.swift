import AVFoundation

final class AlertSoundManager {
    static let shared = AlertSoundManager()

    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var isPlaying = false

    // Tone parameters
    private let toneFrequency: Double = 880.0 // A5
    private let sampleRate: Double = 44100.0
    private let beepDuration: Double = 0.15 // seconds on
    private let silenceDuration: Double = 0.15 // seconds off
    private var phase: Double = 0.0

    private init() {}

    func start() {
        guard !isPlaying else { return }
        isPlaying = true
        phase = 0.0

        configureAudioSession()

        let engine = AVAudioEngine()
        let cycleSamples = Int((beepDuration + silenceDuration) * sampleRate)
        let beepSamples = Int(beepDuration * sampleRate)
        let phaseIncrement = 2.0 * .pi * toneFrequency / sampleRate

        var localPhase = phase
        var sampleIndex = 0

        let node = AVAudioSourceNode { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                let posInCycle = sampleIndex % cycleSamples
                let sample: Float
                if posInCycle < beepSamples {
                    sample = Float(sin(localPhase)) * 0.4
                    localPhase += phaseIncrement
                } else {
                    sample = 0.0
                }
                sampleIndex += 1
                for buffer in ablPointer {
                    let buf = buffer.mData?.assumingMemoryBound(to: Float.self)
                    buf?[frame] = sample
                }
            }
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: nil)

        do {
            try engine.start()
        } catch {
            print("AlertSoundManager: failed to start engine: \(error)")
            isPlaying = false
            return
        }

        self.audioEngine = engine
        self.sourceNode = node
    }

    func stop() {
        guard isPlaying else { return }
        isPlaying = false
        audioEngine?.stop()
        if let node = sourceNode {
            audioEngine?.detach(node)
        }
        audioEngine = nil
        sourceNode = nil
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: .mixWithOthers)
            try session.setActive(true)
        } catch {
            print("AlertSoundManager: audio session error: \(error)")
        }
    }
}

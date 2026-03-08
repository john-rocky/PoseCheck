import Foundation

final class AngleSmoother {
    private let bufferSize = 5
    private let weights: [CGFloat] = [0.05, 0.1, 0.15, 0.25, 0.45]
    private var buffer: [CGFloat] = []

    func addSample(_ value: CGFloat) -> CGFloat {
        buffer.append(value)
        if buffer.count > bufferSize {
            buffer.removeFirst()
        }

        guard !buffer.isEmpty else { return value }

        // Use only the last N weights matching the buffer size
        let startIndex = weights.count - buffer.count
        let activeWeights = Array(weights[startIndex...])
        let totalWeight = activeWeights.reduce(0, +)

        var smoothed: CGFloat = 0
        for (i, sample) in buffer.enumerated() {
            smoothed += sample * activeWeights[i] / totalWeight
        }
        return smoothed
    }

    func reset() {
        buffer.removeAll()
    }
}

import Foundation
import Vision

struct PoseAngles {
    var hipFlexion: CGFloat?    // 腰の屈曲角度
    var kneeFlexion: CGFloat?   // 膝の屈曲角度
    var neckForward: CGFloat?   // 首の前傾角度

    var hipRisk: RiskLevel {
        guard let hip = hipFlexion else { return .safe }
        if hip >= 45 { return .danger }
        if hip >= 20 { return .caution }
        return .safe
    }

    var neckRisk: RiskLevel {
        guard let neck = neckForward else { return .safe }
        if neck >= 35 { return .danger }
        if neck >= 20 { return .caution }
        return .safe
    }

    var overallRisk: RiskLevel {
        let score = totalScore
        if score >= 5 { return .danger }
        if score >= 2 { return .caution }
        return .safe
    }

    var totalScore: Int {
        return hipScore + kneeComboScore + neckScore
    }

    private var hipScore: Int {
        guard let hip = hipFlexion else { return 0 }
        if hip >= 45 { return 4 }
        if hip >= 20 { return 2 }
        return 0
    }

    private var kneeComboScore: Int {
        guard let hip = hipFlexion, let knee = kneeFlexion else { return 0 }
        if hip >= 45 && knee < 30 { return 3 }
        if hip >= 20 && hip < 45 && knee < 30 { return 1 }
        return 0
    }

    private var neckScore: Int {
        guard let neck = neckForward else { return 0 }
        if neck >= 35 { return 2 }
        if neck >= 20 { return 1 }
        return 0
    }
}

struct JointPositions {
    var rightEar: CGPoint?
    var leftEar: CGPoint?
    var rightShoulder: CGPoint?
    var leftShoulder: CGPoint?
    var rightHip: CGPoint?
    var leftHip: CGPoint?
    var rightKnee: CGPoint?
    var leftKnee: CGPoint?
    var rightAnkle: CGPoint?
    var leftAnkle: CGPoint?

    // Screen coordinate versions for drawing
    var screenPositions: [String: CGPoint] = [:]
}

final class PoseAnalyzer {
    private let confidenceThreshold: Float = 0.3

    private let hipSmoother = AngleSmoother()
    private let kneeSmoother = AngleSmoother()
    private let neckSmoother = AngleSmoother()

    func analyze(observation: VNHumanBodyPoseObservation) -> (PoseAngles, JointPositions)? {
        guard let joints = extractJoints(from: observation) else { return nil }

        var angles = PoseAngles()

        // Hip flexion: shoulder -> hip -> knee
        if let shoulder = bestPoint(joints.rightShoulder, joints.leftShoulder),
           let hip = bestPoint(joints.rightHip, joints.leftHip),
           let knee = bestPoint(joints.rightKnee, joints.leftKnee) {
            let rawAngle = calculateAngle(pointA: shoulder, pointB: hip, pointC: knee)
            let flexion = 180 - rawAngle
            angles.hipFlexion = hipSmoother.addSample(max(0, flexion))
        }

        // Knee flexion: hip -> knee -> ankle
        if let hip = bestPoint(joints.rightHip, joints.leftHip),
           let knee = bestPoint(joints.rightKnee, joints.leftKnee),
           let ankle = bestPoint(joints.rightAnkle, joints.leftAnkle) {
            let rawAngle = calculateAngle(pointA: hip, pointB: knee, pointC: ankle)
            let flexion = 180 - rawAngle
            angles.kneeFlexion = kneeSmoother.addSample(max(0, flexion))
        }

        // Neck forward tilt: angle between vertical and shoulder->ear
        if let ear = bestPoint(joints.rightEar, joints.leftEar),
           let shoulder = bestPoint(joints.rightShoulder, joints.leftShoulder) {
            let verticalPoint = CGPoint(x: shoulder.x, y: shoulder.y + 1)
            let neckAngle = calculateAngle(pointA: verticalPoint, pointB: shoulder, pointC: ear)
            angles.neckForward = neckSmoother.addSample(max(0, neckAngle))
        }

        return (angles, joints)
    }

    func reset() {
        hipSmoother.reset()
        kneeSmoother.reset()
        neckSmoother.reset()
    }

    // MARK: - Private

    private func extractJoints(from observation: VNHumanBodyPoseObservation) -> JointPositions? {
        var positions = JointPositions()
        func point(for jointName: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
            guard let recognized = try? observation.recognizedPoint(jointName),
                  recognized.confidence >= confidenceThreshold else {
                return nil
            }
            return recognized.location
        }

        positions.rightEar = point(for: .rightEar)
        positions.leftEar = point(for: .leftEar)
        positions.rightShoulder = point(for: .rightShoulder)
        positions.leftShoulder = point(for: .leftShoulder)
        positions.rightHip = point(for: .rightHip)
        positions.leftHip = point(for: .leftHip)
        positions.rightKnee = point(for: .rightKnee)
        positions.leftKnee = point(for: .leftKnee)
        positions.rightAnkle = point(for: .rightAnkle)
        positions.leftAnkle = point(for: .leftAnkle)

        // At minimum we need shoulder and hip
        let hasShoulders = positions.rightShoulder != nil || positions.leftShoulder != nil
        let hasHips = positions.rightHip != nil || positions.leftHip != nil

        guard hasShoulders && hasHips else { return nil }

        return positions
    }

    private func bestPoint(_ right: CGPoint?, _ left: CGPoint?) -> CGPoint? {
        // Both available: use midpoint for stability
        if let r = right, let l = left {
            return CGPoint(x: (r.x + l.x) / 2, y: (r.y + l.y) / 2)
        }
        return right ?? left
    }

    private func calculateAngle(pointA: CGPoint, pointB: CGPoint, pointC: CGPoint) -> CGFloat {
        let vectorBA = CGVector(dx: pointA.x - pointB.x, dy: pointA.y - pointB.y)
        let vectorBC = CGVector(dx: pointC.x - pointB.x, dy: pointC.y - pointB.y)

        let dotProduct = vectorBA.dx * vectorBC.dx + vectorBA.dy * vectorBC.dy
        let magnitudeBA = sqrt(vectorBA.dx * vectorBA.dx + vectorBA.dy * vectorBA.dy)
        let magnitudeBC = sqrt(vectorBC.dx * vectorBC.dx + vectorBC.dy * vectorBC.dy)

        guard magnitudeBA > 0, magnitudeBC > 0 else { return 0 }

        let cosAngle = dotProduct / (magnitudeBA * magnitudeBC)
        let clampedCos = max(-1.0, min(1.0, cosAngle))
        let angleRadians = acos(clampedCos)

        return angleRadians * 180 / .pi
    }
}

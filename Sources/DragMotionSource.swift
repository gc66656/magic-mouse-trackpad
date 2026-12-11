import CoreGraphics

/// Locks the first deliberate motion source until the held gesture ends.
struct DragMotionSource {
    enum OpticalDecision { case ignore, begin(CGPoint), continueMoving }
    private enum Owner { case touch, optical }

    private let simultaneousWindow = 0.012
    private var owner: Owner?
    private var firstTouchMotion: Double?
    private var opticalSampleStart = -Double.infinity
    private var opticalTravel = CGPoint.zero

    var isOpticalDriving: Bool { owner == .optical }
    var isTouchDriving: Bool { owner == .touch }

    mutating func recordTouchMotion(at time: Double) {
        if owner == nil, firstTouchMotion == nil {
            firstTouchMotion = time
        }
    }

    /// Keep touch movement buffered just long enough for an overlapping
    /// optical sample to qualify. A short gesture still drains on release.
    mutating func canDrain(at time: Double, ending: Bool) -> Bool {
        if owner == nil, let firstTouchMotion {
            guard ending || time - firstTouchMotion > simultaneousWindow else { return false }
            owner = .touch
        }
        return true
    }

    mutating func acceptOptical(_ delta: CGPoint, at time: Double) -> OpticalDecision {
        guard delta != .zero else { return .ignore }
        if owner == .optical { return .continueMoving }
        _ = canDrain(at: time, ending: false)
        if owner == .touch { return .ignore }

        // Require real movement rather than an isolated optical jitter sample.
        if time - opticalSampleStart > 0.045 {
            opticalSampleStart = time
            opticalTravel = .zero
        }
        opticalTravel.x += delta.x
        opticalTravel.y += delta.y
        guard hypot(opticalTravel.x, opticalTravel.y) >= 3 else { return .ignore }
        owner = .optical
        return .begin(opticalTravel)
    }
}

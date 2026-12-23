import CoreGraphics

/// Converts relative motion of the original contacts into one Dock swipe.
struct SpaceSwipeMotion {
    private let contactIDs: Set<Int32>
    private var last: [Int32: CGPoint]
    private var lastTime: Double
    private var displacement: Double
    private var velocity: Double = 0
    private var lastMovementAt: Double
    private let direction: Double
    private static let surfaceTravel = 0.32
    private(set) var progress: Double

    init(contacts: [Int32: CGPoint], contactIDs: Set<Int32>, displacement: Double, toRight: Bool, at time: Double) {
        self.contactIDs = contactIDs
        last = contacts
        lastTime = time
        lastMovementAt = time
        direction = toRight ? -1 : 1
        self.displacement = max(0, displacement * direction)
        progress = min(0.94, self.displacement / Self.surfaceTravel)
    }

    mutating func sample(_ contacts: [Int32: CGPoint], at time: Double) -> Bool {
        guard contacts.count >= 2, contacts.keys.allSatisfy({ contactIDs.contains($0) }) else { return false }
        let elapsed = time - lastTime
        guard elapsed > 0 else { return true }
        let deltas = contacts.compactMap { id, point in last[id].map { Double(point.x - $0.x) } }
        last = contacts
        let delta = deltas.isEmpty ? 0 : deltas.reduce(0, +) / Double(deltas.count)
        lastTime = time
        let previousProgress = progress
        let step = delta * direction
        if abs(step) >= 0.001 { lastMovementAt = time }
        displacement = max(0, min(Self.surfaceTravel * 0.94, displacement + step))
        progress = displacement / Self.surfaceTravel
        let instantaneous = (progress - previousProgress) / elapsed
        velocity += (instantaneous - velocity) * min(1, elapsed / 0.038)
        return true
    }

    func releaseVelocity(at time: Double) -> Double {
        guard time - lastMovementAt <= 0.080 else { return 0 }
        return max(-4.5, min(4.5, velocity))
    }

    func shouldFinish(at time: Double) -> Bool {
        progress >= 0.43 || (progress >= 0.19 && releaseVelocity(at: time) >= 1.25)
    }
}

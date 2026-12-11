import CoreGraphics

/// Collects missing motion components until a native packet or a standalone tick.
struct ScrollAxisFallback {
    private var pending = CGPoint.zero
    private var firstMotionAt: Double?
    private(set) var hasNativeWheel = false
    private var hasNativeHorizontal = false
    private var hasNativeVertical = false

    mutating func sample(_ delta: CGPoint, at time: Double) {
        if !hasNativeHorizontal, delta.x != 0 {
            if firstMotionAt == nil { firstMotionAt = time }
            pending.x += delta.x
        }
        if !hasNativeVertical, firstMotionAt != nil || hasNativeHorizontal { pending.y += delta.y }
    }

    mutating func nativeWheel(hasHorizontal: Bool, hasVertical: Bool) -> CGPoint {
        guard hasHorizontal || hasVertical else { return .zero }
        hasNativeWheel = true
        hasNativeHorizontal = hasNativeHorizontal || hasHorizontal
        hasNativeVertical = hasNativeVertical || hasVertical
        if hasNativeHorizontal { pending.x = 0 }
        if hasNativeVertical { pending.y = 0 }
        return drain()
    }

    mutating func standalone(at time: Double, ended: Bool, active: Bool) -> CGPoint {
        guard !hasNativeWheel, let firstMotionAt,
              ended || time - firstMotionAt >= 0.035,
              active || pending.x != 0 else { return .zero }
        return drain()
    }

    private mutating func drain() -> CGPoint {
        let delta = pending
        pending = .zero
        return delta
    }
}

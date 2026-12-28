import CoreGraphics
import Foundation

/// Classifies a pair of contacts and filters the centroid used for scrolling.
struct MapGesture {
    enum Kind: Int64 { case scroll = 6, magnify = 8, rotate = 5 }

    private struct Geometry {
        let center: CGPoint
        let vector: CGPoint
        var distance: Double { hypot(vector.x, vector.y) }
        var angle: Double { atan2(vector.y, vector.x) }
    }

    private var origin: Geometry?
    private var previous: Geometry?
    private var firstID: Int32?
    private var secondID: Int32?
    private(set) var kind: Kind?
    private(set) var fallbackScrollDelta = CGPoint.zero
    private var scrollCenter = CGPoint.zero

    func tracks(_ touch: MTTouch) -> Bool {
        firstID == touch.identifier || secondID == touch.identifier
    }

    func tracks(_ a: MTTouch, _ b: MTTouch) -> Bool {
        firstID == min(a.identifier, b.identifier) && secondID == max(a.identifier, b.identifier)
    }

    mutating func update(_ a: MTTouch, _ b: MTTouch, rebaseScroll: Bool = false) -> Double {
        fallbackScrollDelta = .zero
        let (first, second) = a.identifier < b.identifier ? (a, b) : (b, a)
        // The surface is narrower across the mouse than along its length.
        let x = Double(first.normalized.position.x) * 0.72
        let y = Double(first.normalized.position.y)
        let u = Double(second.normalized.position.x) * 0.72
        let v = Double(second.normalized.position.y)
        let now = Geometry(
            center: CGPoint(x: (x + u) / 2, y: (y + v) / 2),
            vector: CGPoint(x: u - x, y: v - y)
        )
        if rebaseScroll {
            firstID = first.identifier
            secondID = second.identifier
            previous = now
            scrollCenter = now.center
            if kind == nil { origin = now }
            return 0
        }
        guard let origin, let previous,
              firstID == first.identifier, secondID == second.identifier else {
            self.origin = now
            self.previous = now
            firstID = first.identifier
            secondID = second.identifier
            return 0
        }
        self.previous = now
        if kind == nil {
            let dx = now.center.x - origin.center.x
            let dy = now.center.y - origin.center.y
            let travel = hypot(dx, dy)
            let pinch = abs(now.distance - origin.distance)
            let turn = abs(Self.angleDelta(now.angle, origin.angle))
            let turnTravel = turn * min(now.distance, origin.distance) / 2
            let canTransform = min(now.distance, origin.distance) >= 0.12
            let mostlyHorizontal = abs(dx) > abs(dy) * 2
            let scrollMotion = scrollMovement(CGPoint(x: dx, y: dy), startingAt: origin.center.y)
            let scrollThreshold = mostlyHorizontal ? 0.006 : 0.008
            let spreadX = (now.vector.x - origin.vector.x) / 2
            let spreadY = (now.vector.y - origin.vector.y) / 2
            let firstMotion = CGPoint(x: dx - spreadX, y: dy - spreadY)
            let secondMotion = CGPoint(x: dx + spreadX, y: dy + spreadY)
            let firstDistance = hypot(firstMotion.x, firstMotion.y)
            let secondDistance = hypot(secondMotion.x, secondMotion.y)
            let aligned = firstMotion.x * secondMotion.x + firstMotion.y * secondMotion.y
                > firstDistance * secondDistance * 0.45
            let coherentSideways = abs(dx) >= abs(dy) * 0.45 && travel >= 0.0055
                && min(firstDistance, secondDistance) >= 0.0015 && aligned
            // Staggered fingertips often travel unequal distances. Require
            // positive motion from both, without requiring matching reach.
            let unequalStroke = travel >= 0.006 && aligned
                && min(firstDistance, secondDistance) >= 0.0012
                && max(firstDistance, secondDistance) >= 0.008
            if coherentSideways || unequalStroke {
                kind = .scroll
            } else if canTransform, pinch >= 0.041, pinch >= travel * 2.4, pinch > turnTravel * 1.75 {
                kind = .magnify
            } else if canTransform, turn >= 0.24, turnTravel >= 0.023,
                      turnTravel >= travel * 1.25, turnTravel > pinch * 0.95 {
                kind = .rotate
            } else if hypot(scrollMotion.x, scrollMotion.y) >= scrollThreshold,
                      travel > pinch * 0.70, travel > turnTravel * 1.10 {
                // A short stroke can scroll when both fingertips advance in the same direction.
                // This rejects a pivot around a stationary finger at the lower threshold.
                let vectorDX = now.vector.x - origin.vector.x
                let vectorDY = now.vector.y - origin.vector.y
                let lessTravel = travel - abs(dx * vectorDX + dy * vectorDY) / (2 * travel)
                if lessTravel >= (mostlyHorizontal ? 0.0015 : 0.002) {
                    kind = .scroll
                }
            }
            if kind == .scroll {
                scrollCenter = now.center
                fallbackScrollDelta = filteredAxisMotion(dx: dx, dy: dy)
            }
            return 0
        }
        switch kind {
        case .scroll:
            let dx = now.center.x - scrollCenter.x
            let dy = now.center.y - scrollCenter.y
            let distance = hypot(dx, dy)
            let frameX = now.center.x - previous.center.x
            let frameY = now.center.y - previous.center.y
            let frameTravel = hypot(frameX, frameY)
            let deadZone = max(0.0003, 0.0014 - frameTravel * 0.15)
            if distance > deadZone {
                let scale = (distance - deadZone) / distance
                scrollCenter.x += dx * scale
                scrollCenter.y += dy * scale
                fallbackScrollDelta = filteredAxisMotion(dx: dx * scale, dy: dy * scale)
            }
            return 0
        case .magnify:
            guard min(previous.distance, now.distance) >= 0.06 else { return 0 }
            return max(-0.14, min(0.14, log(now.distance / previous.distance)))
        case .rotate:
            guard min(previous.distance, now.distance) >= 0.10 else { return 0 }
            return max(-8, min(8, Self.angleDelta(now.angle, previous.angle) * 180 / .pi))
        case nil:
            return 0
        }
    }

    /// Vertical strokes need more gain when they start close to the edge they
    /// are moving toward. Anchor the gain to the starting position.
    private func scrollMovement(_ motion: CGPoint, startingAt y: Double) -> CGPoint {
        let vertical = abs(motion.y)
        guard vertical > abs(motion.x) * 0.5 else { return motion }
        let forward = motion.y > 0
        let progressTowardEdge = forward ? y : 1 - y
        let nearEdge = min(1, max(0, (progressTowardEdge - 0.35) / 0.45))
        let verticalShare = (vertical - abs(motion.x) * 0.5) / hypot(motion.x, motion.y)
        let boost = forward ? 0.24 + 0.38 * nearEdge : 0.22 + 0.28 * nearEdge
        return CGPoint(x: motion.x, y: motion.y * (1 + boost * verticalShare))
    }

    /// Suppress cross-axis jitter gradually, with no discrete direction lock.
    private func filteredAxisMotion(dx: Double, dy: Double) -> CGPoint {
        func weighted(_ primary: Double, across secondary: Double) -> Double {
            let ratio = abs(primary) / max(abs(secondary), 0.0001)
            let t = min(1, max(0, (ratio - 0.06) / 0.26))
            return primary * t * t * (3 - 2 * t)
        }
        return CGPoint(x: weighted(dx, across: dy), y: weighted(dy, across: dx))
    }

    private static func angleDelta(_ current: Double, _ previous: Double) -> Double {
        let delta = current - previous
        return atan2(sin(delta), cos(delta))
    }
}

enum MapGestureEvent {
    enum Phase: Int64 { case began = 1, changed = 2, ended = 4 }

    /// The scroll-wheel packet describes pixel motion. AppKit also uses the
    /// gesture envelope to track an in-progress swipe between pages.
    static func makeScroll(_ delta: CGPoint, from wheel: CGEvent, phase: Int64) -> CGEvent? {
        guard let event = CGEvent(source: nil),
              let gestureType = CGEventType(rawValue: 29),
              let subtype = CGEventField(rawValue: 110),
              let horizontal = CGEventField(rawValue: 116),
              let vertical = CGEventField(rawValue: 119),
              let phaseField = CGEventField(rawValue: 132) else { return nil }
        event.type = gestureType
        event.location = wheel.location
        event.timestamp = wheel.timestamp
        event.setIntegerValueField(subtype, value: MapGesture.Kind.scroll.rawValue)
        event.setDoubleValueField(horizontal, value: delta.x)
        event.setDoubleValueField(vertical, value: delta.y)
        event.setIntegerValueField(phaseField, value: phase)
        return event
    }

    /// AppKit decodes these Quartz gesture fields into magnify(with:) and rotate(with:).
    static func make(_ kind: MapGesture.Kind, _ phase: Phase, amount: Double, at location: CGPoint) -> CGEvent? {
        guard kind != .scroll, let event = CGEvent(source: nil),
              let gestureType = CGEventType(rawValue: 29),
              let subtype = CGEventField(rawValue: 110),
              let value = CGEventField(rawValue: kind == .magnify ? 113 : 114),
              let phaseField = CGEventField(rawValue: 132) else { return nil }
        event.type = gestureType
        event.location = location
        event.setIntegerValueField(subtype, value: kind.rawValue)
        event.setDoubleValueField(value, value: amount)
        event.setIntegerValueField(phaseField, value: phase.rawValue)
        return event
    }
}

import CoreGraphics
import Foundation

/// Estimates release speed from touch samples, before the output timer batches them.
struct TouchScrollMotion {
    private var time: Double?
    private var recent = CGPoint.zero
    private var trend = CGPoint.zero

    mutating func sample(_ delta: CGPoint, at now: Double) {
        defer { time = now }
        guard let time, now > time else { return }
        let dt = now - time
        guard dt < 0.08 else {
            recent = .zero
            trend = .zero
            return
        }
        let interval = max(0.004, dt)
        let fast = 1 - exp(-interval / 0.020)
        let slow = 1 - exp(-interval / 0.050)
        let speed = CGPoint(x: delta.x / interval, y: delta.y / interval)
        recent.x += (speed.x - recent.x) * fast
        recent.y += (speed.y - recent.y) * fast
        trend.x += (speed.x - trend.x) * slow
        trend.y += (speed.y - trend.y) * slow
    }

    func releaseVelocity(at now: Double) -> CGPoint {
        guard let time, now - time < 0.085 else { return .zero }
        // Recent acceleration changes the launch speed. Deceleration and
        // stationary samples shorten the tail instead of extending the gesture.
        let age = max(0, now - time - 0.016)
        let decay = exp(-age / 0.040)
        let projected = CGPoint(x: recent.x * 1.20 - trend.x * 0.20,
                                y: recent.y * 1.20 - trend.y * 0.20)
        guard projected.x * recent.x + projected.y * recent.y > 0 else { return .zero }
        return CGPoint(x: projected.x * decay, y: projected.y * decay)
    }
}

/// Main-queue output for a two-finger scroll and its momentum tail.
struct TouchScrollOutput {
    static let signature: Int64 = 0x4D4D_5453
    private static let eventSource = CGEventSource(stateID: .hidSystemState)
    private var direct = false
    var isDirect: Bool { direct }
    private var momentum = false
    private var velocity = CGPoint.zero
    private var bufferedMotion = CGPoint.zero
    private var remainder = CGPoint.zero
    private var lastTick: Double?
    private var momentumAge = 0.0
    private var friction = 12.0
    private var inverted = false

    mutating func update(_ delta: CGPoint, scrolling: Bool, touching: Bool, now: Double,
                         releaseVelocity: CGPoint = .zero, inverted: Bool = true) {
        self.inverted = inverted
        let elapsed = min(0.025, max(0.004, now - (lastTick ?? now - 1.0 / 120)))
        lastTick = now

        if touching && momentum {
            post(.zero, phase: 0, momentumPhase: 3)
            momentum = false
            velocity = .zero
            remainder = .zero
        }

        if delta != .zero {
            if !direct {
                post(.zero, phase: 128, momentumPhase: 0)
            }
            bufferedMotion.x += delta.x
            bufferedMotion.y += delta.y
        }

        if direct || delta != .zero {
            let speed = hypot(releaseVelocity.x, releaseVelocity.y)
            let response = 0.011 - min(1, speed / 850) * 0.005
            let weight = scrolling ? 1 - exp(-elapsed / response) : 1
            let step = CGPoint(x: bufferedMotion.x * weight, y: bufferedMotion.y * weight)
            bufferedMotion.x -= step.x
            bufferedMotion.y -= step.y
            post(step, phase: direct ? 2 : 1, momentumPhase: 0)
            direct = scrolling

            if !scrolling {
                post(.zero, phase: 4, momentumPhase: 0)
                if !touching, speed >= 100 {
                    let limit = min(1, 1800 / speed)
                    velocity = CGPoint(x: releaseVelocity.x * limit, y: releaseVelocity.y * limit)
                    momentum = true
                    momentumAge = 0
                    friction = 19 - min(1, speed / 1300) * 8
                    post(.zero, phase: 0, momentumPhase: 1)
                } else {
                    // Close any momentum that the recipient starts on its own.
                    post(.zero, phase: 0, momentumPhase: 3)
                    remainder = .zero
                }
            }
            return
        }

        if momentum {
            let decay = exp(-elapsed * friction)
            let distanceFactor = (1 - decay) / friction
            let step = CGPoint(x: velocity.x * distanceFactor, y: velocity.y * distanceFactor)
            velocity.x *= decay
            velocity.y *= decay
            momentumAge += elapsed
            if hypot(velocity.x, velocity.y) < 18 || momentumAge >= 0.45 {
                post(.zero, phase: 0, momentumPhase: 3)
                momentum = false
                remainder = .zero
            } else {
                post(step, phase: 0, momentumPhase: 2)
            }
        }
    }

    mutating func cancel() {
        if direct { post(.zero, phase: 8, momentumPhase: 0) }
        if momentum { post(.zero, phase: 0, momentumPhase: 3) }
        self = TouchScrollOutput()
    }

    private mutating func post(_ delta: CGPoint, phase: Int64, momentumPhase: Int64) {
        let x = delta.x + remainder.x
        let y = delta.y + remainder.y
        let dx = x.rounded()
        let dy = y.rounded()
        remainder = CGPoint(x: x - dx, y: y - dy)
        if dx == 0, dy == 0, abs(delta.x) < 0.015, abs(delta.y) < 0.015,
           phase == 2 || momentumPhase == 2 { return }
        guard let event = CGEvent(scrollWheelEvent2Source: Self.eventSource, units: .pixel, wheelCount: 2,
                                  wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else { return }
        event.setIntegerValueField(.eventSourceUserData, value: Self.signature)
        // Quartz derives its fixed-point line deltas from pixels per line.
        // Use the same scale for fractional samples as for integer pixel deltas.
        let pixelsPerLine = Self.eventSource?.pixelsPerLine ?? 10
        if pixelsPerLine > 0 {
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: delta.y / pixelsPerLine)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: delta.x / pixelsPerLine)
        }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        event.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentumPhase)
        if let directionField = CGEventField(rawValue: 137) {
            event.setIntegerValueField(directionField, value: inverted ? 1 : 0)
        }
        event.post(tap: .cghidEventTap)
        if phase != 0 {
            MapGestureEvent.makeScroll(delta, from: event, phase: phase)?.post(tap: .cghidEventTap)
        }
    }
}

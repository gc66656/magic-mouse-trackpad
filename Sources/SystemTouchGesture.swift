import CoreGraphics
import Foundation

struct SystemTouchGesture {
    enum Action: Equatable {
        case spaceLeft, spaceRight, missionControl, appWindows, showApps, showDesktop

        var localizedDescription: String {
            switch self {
            case .spaceLeft, .spaceRight:
                return appLocalizedString("Three-finger swipe between spaces", comment: "System gesture event")
            case .missionControl:
                return appLocalizedString("Three-finger swipe up: Mission Control", comment: "System gesture event")
            case .appWindows:
                return appLocalizedString("Three-finger swipe down: App windows", comment: "System gesture event")
            case .showApps:
                return appLocalizedString("Three-finger pinch: Show Apps", comment: "System gesture event")
            case .showDesktop:
                return appLocalizedString("Three-finger spread: Show Desktop", comment: "System gesture event")
            }
        }
    }

    private var initial: [Int32: CGPoint] = [:]
    private var startedAt = 0.0
    private var ignoredUntilRelease = false
    private var lastCompleteFrame = 0.0
    private var previousFrame: [Int32: CGPoint] = [:]
    private var previousAt = -Double.infinity
    private var peak = 0
    private var continuousAction: Action?
    private var continuousBaselineAt = 0.0
    private(set) var recognizedFingerCount = 0
    private(set) var swipeDisplacement = 0.0
    private(set) var consumed = false

    var swipeContactIDs: Set<Int32> { Set(initial.keys) }

    var isTracking: Bool { !initial.isEmpty || ignoredUntilRelease }

    mutating func update(_ contacts: [Int32: CGPoint], entering: [Int32: CGPoint] = [:],
                         at time: Double, blocked: Bool, swipeEnabled: Bool = true) -> Action? {
        if contacts.isEmpty {
            self = Self()
            return nil
        }
        guard !ignoredUntilRelease else { return nil }
        if consumed {
            if blocked { continuousAction = nil }
            guard let action = continuousAction else { return nil }
            return continueGesture(action, contacts: contacts, at: time)
        }

        if blocked {
            self = Self()
            return nil
        }

        let count = contacts.count
        let priorFrame = previousFrame
        let priorAt = previousAt
        previousFrame = contacts.merging(entering) { active, _ in active }
        previousAt = time

        if count > 3 {
            ignoredUntilRelease = true
            initial.removeAll(keepingCapacity: true)
            return nil
        }

        let sameContacts = contacts.keys.allSatisfy { initial[$0] != nil }
        if count == 3 {
            lastCompleteFrame = time
            if peak != count || !sameContacts || time - startedAt > 1.25 {
                initial = contacts
                if time - priorAt <= 0.05 {
                    for id in contacts.keys {
                        if let earlier = priorFrame[id] { initial[id] = earlier }
                    }
                    startedAt = priorAt
                } else {
                    startedAt = time
                }
                peak = count
            }
        } else if peak != 3 || !sameContacts || count != 2 || time - lastCompleteFrame > 0.13 {
            initial.removeAll(keepingCapacity: true)
            peak = 0
            return nil
        }

        guard time - startedAt >= 0.025 else { return nil }
        let pinchAction = count == 3 ? pinch(contacts) : nil
        let action = pinchAction
            ?? (swipeEnabled ? swipe(contacts) : nil)
            ?? (count == 3 ? verticalSwipe(contacts) : nil)
        if let action {
            consumed = true
            recognizedFingerCount = 3
            switch action {
            case .missionControl, .appWindows, .showApps, .showDesktop:
                continuousAction = action
                initial = contacts
                continuousBaselineAt = time
                lastCompleteFrame = time
            case .spaceLeft, .spaceRight:
                break
            }
        }
        return action
    }

    private mutating func continueGesture(_ action: Action, contacts: [Int32: CGPoint], at time: Double) -> Action? {
        if contacts.count > 3 || !contacts.keys.allSatisfy({ initial[$0] != nil }) {
            continuousAction = nil
            return nil
        }
        guard contacts.count == 3 else { return nil }
        if time - lastCompleteFrame > 0.15 {
            initial = contacts
            continuousBaselineAt = time
        }
        lastCompleteFrame = time

        // Follow the furthest point in the first direction. A new action
        // requires a deliberate motion away from that point with the same fingers.
        if continuingInSameDirection(action, contacts: contacts) {
            initial = contacts
            continuousBaselineAt = time
            return nil
        }
        guard time - continuousBaselineAt >= 0.025 else { return nil }
        let next = pinch(contacts) ?? verticalSwipe(contacts)
        guard let next, next != action else { return nil }
        continuousAction = next
        initial = contacts
        continuousBaselineAt = time
        return next
    }

    private func continuingInSameDirection(_ action: Action, contacts: [Int32: CGPoint]) -> Bool {
        switch action {
        case .missionControl, .appWindows:
            let vertical = contacts.reduce(CGFloat.zero) { result, item in
                result + item.value.y - (initial[item.key]?.y ?? item.value.y)
            }
            return action == .missionControl ? vertical > 0.004 : vertical < -0.004
        case .showApps, .showDesktop:
            guard let thumbID, let startThumb = initial[thumbID], let currentThumb = contacts[thumbID] else { return false }
            let change = initial.reduce(CGFloat.zero) { result, item in
                guard item.key != thumbID, let current = contacts[item.key] else { return result }
                return result + hypot(current.x - currentThumb.x, current.y - currentThumb.y)
                    - hypot(item.value.x - startThumb.x, item.value.y - startThumb.y)
            }
            return action == .showApps ? change < -0.004 : change > 0.004
        case .spaceLeft, .spaceRight:
            return false
        }
    }

    private mutating func swipe(_ contacts: [Int32: CGPoint]) -> Action? {
        let deltas = contacts.compactMap { id, end in
            initial[id].map { CGPoint(x: end.x - $0.x, y: end.y - $0.y) }
        }
        let x = deltas.reduce(0) { $0 + $1.x } / CGFloat(deltas.count)
        let y = deltas.reduce(0) { $0 + abs($1.y) } / CGFloat(deltas.count)
        let direction: CGFloat = x > 0 ? 1 : -1
        let forward = deltas.map { direction * $0.x }
        let minimum = deltas.count == 2 ? 0.068 : 0.050
        guard abs(x) >= minimum, abs(x) >= 1.22 * y,
              forward.filter({ $0 >= (deltas.count == 2 ? 0.050 : 0.031) }).count >= 2,
              forward.allSatisfy({ $0 >= -0.013 }) else { return nil }
        if let thumbID, let thumbStart = initial[thumbID], let thumbNow = contacts[thumbID],
           direction * (thumbNow.x - thumbStart.x) < min(0.025, abs(x) * 0.31) {
            // Holding the thumb low while the fingertips move is the pinch posture.
            return nil
        }
        swipeDisplacement = Double(x)
        return x > 0 ? .spaceLeft : .spaceRight
    }

    private func verticalSwipe(_ contacts: [Int32: CGPoint]) -> Action? {
        let deltas = contacts.compactMap { id, current in
            initial[id].map { CGPoint(x: current.x - $0.x, y: current.y - $0.y) }
        }
        let y = deltas.reduce(0) { $0 + $1.y } / 3
        let horizontalTravel = deltas.reduce(0) { $0 + abs($1.x) } / 3
        let direction: CGFloat = y > 0 ? 1 : -1
        guard abs(y) >= 0.061, abs(y) >= 1.5 * horizontalTravel,
              deltas.allSatisfy({ direction * $0.y >= 0.027 }) else { return nil }
        return y > 0 ? .missionControl : .appWindows
    }

    private var thumbID: Int32? {
        let ordered = initial.sorted { $0.value.y < $1.value.y }
        guard ordered.count == 3,
              ordered[1].value.y - ordered[0].value.y >= 0.11,
              ordered[2].value.y - ordered[1].value.y <= 0.15 else { return nil }
        return ordered[0].key
    }

    private func pinch(_ contacts: [Int32: CGPoint]) -> Action? {
        guard let thumbID, let startingThumb = initial[thumbID],
              let currentThumb = contacts[thumbID] else { return nil }
        let fingertips = initial.filter { $0.key != thumbID }
        var changes: [CGFloat] = []
        var motion: [CGPoint] = []
        for (id, start) in fingertips {
            guard let current = contacts[id] else { return nil }
            let before = hypot(start.x - startingThumb.x, start.y - startingThumb.y)
            let after = hypot(current.x - currentThumb.x, current.y - currentThumb.y)
            changes.append(after - before)
            motion.append(CGPoint(x: current.x - start.x, y: current.y - start.y))
        }
        let change = changes.reduce(0, +) / 2
        let direction: CGFloat = change > 0 ? 1 : -1
        let thumbMotion = CGPoint(x: currentThumb.x - startingThumb.x, y: currentThumb.y - startingThumb.y)
        let relativeY = motion.reduce(0) { $0 + $1.y } / 2 - thumbMotion.y
        let opposingX = motion[0].x * motion[1].x <= 0 && abs(motion[0].x - motion[1].x) >= 0.060
        guard abs(change) >= 0.043,
              changes.allSatisfy({ direction * $0 >= 0.025 }),
              direction * relativeY >= 0.026 || opposingX else { return nil }
        return change < 0 ? .showApps : .showDesktop
    }
}

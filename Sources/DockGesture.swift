import AppKit
import CoreGraphics
import Darwin

// Dock swipe event layout adapted from iss by joshuarli (ISC).
// See THIRD_PARTY_NOTICES.md.
enum DockGesture {
    private static let queue = DispatchQueue(label: "com.mori0818.magicmousetoolkit.dockGesture")
    private static let needsHIDPayload = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27
    private typealias NotifyDock = @convention(c) (CFString, UInt32) -> Int32
    private static let notifyDock: NotifyDock? = {
        guard let library = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
              let symbol = dlsym(library, "CoreDockSendNotification") else { return nil }
        return unsafeBitCast(symbol, to: NotifyDock.self)
    }()

    static func showDesktop() -> Bool {
        notifyDock?("com.apple.showdesktop.awake" as CFString, 0) == 0
    }

    static func showMissionControl() -> Bool {
        notifyDock?("com.apple.expose.awake" as CFString, 0) == 0
    }

    static func showAppWindows() -> Bool {
        notifyDock?("com.apple.expose.front.awake" as CFString, 0) == 0
    }

    // Only the output queue accesses the active direction. Touch callbacks
    // enqueue phases in arrival order, including the final release or cancel.
    private static var swipeSign: Double?
    private static var lastProgress = 0.0

    static func beginSpaceSwipe(toRight: Bool, progress: Double) {
        queue.async {
            guard CGPreflightPostEventAccess() else {
                report(success: false)
                return
            }
            if swipeSign != nil { endSwipeOnQueue(progress: lastProgress, velocity: 0, cancelled: true) }
            let natural = UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true
            let sign: Double = toRight != (needsHIDPayload && natural) ? 1 : -1
            guard postPhase(1, sign: sign, progress: 0, velocity: 0) else {
                report(success: false)
                return
            }
            swipeSign = sign
            lastProgress = 0
            if progress > 0, postPhase(2, sign: sign, progress: progress, velocity: 0) {
                lastProgress = progress
            }
        }
    }

    static func updateSpaceSwipe(progress: Double) {
        queue.async {
            guard let sign = swipeSign, abs(lastProgress - progress) >= 0.001 else { return }
            if postPhase(2, sign: sign, progress: progress, velocity: 0) { lastProgress = progress }
        }
    }

    static func endSpaceSwipe(progress: Double, velocity: Double, cancelled: Bool) {
        queue.async { endSwipeOnQueue(progress: progress, velocity: velocity, cancelled: cancelled) }
    }

    private static func endSwipeOnQueue(progress: Double, velocity: Double, cancelled: Bool) {
        guard let sign = swipeSign else { return }
        swipeSign = nil
        lastProgress = 0
        let sent = postPhase(cancelled ? 8 : 4, sign: sign, progress: progress, velocity: cancelled ? 0 : velocity)
        MMTLog.log("Dock swipe \(cancelled ? "cancelled" : "released"): progress=\(progress), velocity=\(velocity)")
        report(success: sent)
    }

    private static func postPhase(_ phase: Int, sign: Double, progress: Double, velocity: Double) -> Bool {
        guard let event = makeSwipe(phase: phase, sign: sign, progress: progress, velocity: velocity),
              let companion = CGEvent(source: nil), let dockType = CGEventField(rawValue: 55) else { return false }
        companion.setIntegerValueField(dockType, value: 29)
        event.post(tap: .cgSessionEventTap)
        companion.post(tap: .cgSessionEventTap)
        return true
    }

    // Used by the built-in Dock diagnostic to exercise an ordinary swipe.
    static func switchSpace(toRight: Bool) {
        beginSpaceSwipe(toRight: toRight, progress: 0)
        for step in 1...12 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(step) * 0.025) {
                updateSpaceSwipe(progress: Double(step) * 0.065)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.33) {
            endSpaceSwipe(progress: 0.78, velocity: 2, cancelled: false)
        }
    }

    static func report(success: Bool) {
        MMTLog.log("Dock gesture submitted: \(success)")
        DebugFeed.shared.pushEvent(success
            ? appLocalizedString("Dock gesture sent", comment: "System gesture result")
            : appLocalizedString("Could not send Dock gesture", comment: "System gesture result"))
    }

    private static func makeSwipe(phase: Int, sign: Double, progress: Double, velocity: Double) -> CGEvent? {
        guard let event = CGEvent(source: nil) else { return nil }
        let timestamp = mach_absolute_time()
        event.timestamp = timestamp
        func integer(_ field: UInt32, _ value: Int64) {
            if let key = CGEventField(rawValue: field) { event.setIntegerValueField(key, value: value) }
        }
        func decimal(_ field: UInt32, _ value: Double) {
            if let key = CGEventField(rawValue: field) { event.setDoubleValueField(key, value: value) }
        }
        integer(55, 30)   // Dock control
        integer(110, 23)  // Fluid-touch swipe
        integer(123, 1)   // Horizontal
        integer(132, Int64(phase))
        if !needsHIDPayload {
            let signedProgress = Float(sign * progress)
            integer(135, Int64(Int32(bitPattern: signedProgress.bitPattern)))
            decimal(124, sign * progress)
            decimal(139, Double(Float.leastNonzeroMagnitude))
            if phase == 4 { decimal(129, sign * velocity) }
            return event
        }

        let signedVelocity = phase == 4 ? sign * velocity : 0
        decimal(124, sign * progress)
        decimal(125, 0.1)
        decimal(129, signedVelocity)
        integer(134, Int64(phase))
        decimal(138, 3)
        decimal(169, Double(timestamp))
        // The session event on macOS 27 carries a fluid-touch HID queue record.
        guard var data = event.__data(allocator: nil) as Data?, data.starts(with: [0, 0, 0, 2]) else { return nil }
        let payloadSize: UInt16 = phase == 4 ? 96 : 68
        append(payloadSize.bigEndian, to: &data)
        append(UInt16(4205).bigEndian, to: &data)
        append(timestamp.littleEndian, to: &data)
        append(UInt64(0), to: &data) // Sender
        append(UInt32(0), to: &data) // Queue options
        append(UInt32(0), to: &data) // Attributes length
        append(UInt32(phase == 4 ? 2 : 1).littleEndian, to: &data)
        append(UInt32(40).littleEndian, to: &data)
        append(UInt32(23).littleEndian, to: &data)
        append((UInt32(phase) << 24).littleEndian, to: &data)
        append(UInt32(0), to: &data) // Depth and padding
        append(Int32(0.1 * 65536).littleEndian, to: &data)
        append(UInt32(0), to: &data) // Position y
        append(UInt32(0), to: &data) // Position z
        append(UInt32(0), to: &data) // Swipe mask
        append(UInt16(1).littleEndian, to: &data) // Horizontal
        append(UInt16(3).littleEndian, to: &data) // Dock primary
        append(Int32(sign * progress * 65536).littleEndian, to: &data)
        if phase == 4 {
            append(UInt32(28).littleEndian, to: &data)
            append(UInt32(9).littleEndian, to: &data) // Velocity
            append(UInt32(0), to: &data)
            append(UInt32(1).littleEndian, to: &data) // Child depth
            append(Int32(signedVelocity * 65536).littleEndian, to: &data)
            append(UInt32(0), to: &data)
            append(UInt32(0), to: &data)
        }
        return CGEvent(withDataAllocator: nil, data: data as CFData)
    }

    private static func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        withUnsafeBytes(of: value) { data.append(contentsOf: $0) }
    }
}

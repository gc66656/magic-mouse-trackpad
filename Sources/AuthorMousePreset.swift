import AppKit
import CoreFoundation

/// Snapshot of the author's Magic Mouse configuration.
enum AuthorMousePreset {
    static let driverDomain = "com.apple.driver.AppleBluetoothMultitouch.mouse"
    static let trackingSpeed = 1.5
    static let naturalScrolling = false
    static let linearPointer = false
    static let doubleClickInterval = 0.5

    private static let systemValues: [String: Any] = [
        "com.apple.mouse.scaling": trackingSpeed,
        "com.apple.mouse.linear": linearPointer,
        "com.apple.swipescrolldirection": naturalScrolling,
        "com.apple.mouse.doubleClickThreshold": doubleClickInterval,
        "AppleEnableMouseSwipeNavigateWithScrolls": true,
    ]

    private static let magicMouseValues: [String: Any] = [
        "MouseButtonMode": "TwoButton",
        "MouseButtonDivision": 55,
        "MouseVerticalScroll": true,
        "MouseHorizontalScroll": true,
        "MouseMomentumScroll": true,
        "MouseOneFingerDoubleTapGesture": 1,
        "MouseTwoFingerDoubleTapGesture": 3,
        "MouseTwoFingerHorizSwipeGesture": 0,
    ]

    @discardableResult
    static func apply() -> Bool {
        let naturalKey = "com.apple.swipescrolldirection" as CFString
        let oldNatural = CFPreferencesCopyValue(naturalKey, kCFPreferencesAnyApplication,
                                               kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? NSNumber
        let globalSaved = write(systemValues, domain: kCFPreferencesAnyApplication)
        let driverSaved = write(magicMouseValues, domain: driverDomain as CFString)
        if globalSaved, oldNatural?.boolValue != naturalScrolling {
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("SwipeScrollDirectionDidChangeNotification"),
                object: nil, userInfo: nil, deliverImmediately: true
            )
        }
        let pointerApplied = globalSaved && PointerSpeedManager.shared.applySystemPointerPreset(
            speed: trackingSpeed, linear: linearPointer
        )
        TrackpadModeController.shared.applyAuthorModePreference()
        AppSettings.shared.applyAuthorMousePreset()
        return globalSaved && driverSaved && pointerApplied
    }

    private static func write(_ values: [String: Any], domain: CFString) -> Bool {
        for (key, value) in values {
            let existing = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            if let existing, CFEqual(existing, value as CFTypeRef) { continue }
            CFPreferencesSetValue(key as CFString, value as CFTypeRef, domain,
                                  kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        return CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}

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

    enum Outcome {
        case saved, systemIncomplete, pointerUnconfirmed

        var message: String {
            switch self {
            case .saved: return appLocalizedString("作者の設定を保存しました。", comment: "Saved")
            case .systemIncomplete: return appLocalizedString("アプリ設定を適用しました。一部のシステム設定を反映できませんでした。", comment: "System settings incomplete")
            case .pointerUnconfirmed: return appLocalizedString("App settings applied. Check pointer speed and acceleration in System Settings → Mouse. macOS did not confirm the live pointer settings.", comment: "Live pointer update unconfirmed")
            }
        }
    }

    @discardableResult
    static func apply() -> Outcome {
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
        guard globalSaved && driverSaved else { return .systemIncomplete }
        return pointerApplied ? .saved : .pointerUnconfirmed
    }

    private static func write(_ values: [String: Any], domain: CFString) -> Bool {
        for (key, value) in values {
            let existing = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            if let existing, CFEqual(existing, value as CFTypeRef) { continue }
            CFPreferencesSetValue(key as CFString, value as CFTypeRef, domain,
                                  kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        guard CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) else { return false }
        return values.allSatisfy { key, value in
            guard let stored = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) else { return false }
            return CFEqual(stored, value as CFTypeRef)
        }
    }
}

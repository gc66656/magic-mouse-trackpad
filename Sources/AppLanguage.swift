import Foundation

enum AppLanguage: String, CaseIterable {
    static let preferenceKey = "mmt.ui.language"
    static let didChange = Notification.Name("com.mori0818.magicmousetoolkit.languageChanged")

    case system, simplifiedChinese = "zh-Hans", japanese = "ja", english = "en"

    private static let bundles: [AppLanguage: Bundle] = Dictionary(uniqueKeysWithValues:
        allCases.compactMap { language in
            guard language != .system,
                  let url = Bundle.main.url(forResource: language.rawValue, withExtension: "lproj"),
                  let bundle = Bundle(url: url) else { return nil }
            return (language, bundle)
        }
    )

    var title: String {
        switch self {
        case .system: return appLocalizedString("Follow macOS", comment: "App language option")
        case .simplifiedChinese: return "简体中文"
        case .japanese: return "日本語"
        case .english: return "English"
        }
    }

    var locale: Locale {
        self == .system ? .autoupdatingCurrent : Locale(identifier: rawValue)
    }

    static func localized(_ key: String, comment: String) -> String {
        let preference = UserDefaults.standard.string(forKey: preferenceKey)
        let language = preference.flatMap(Self.init(rawValue:)) ?? .system
        let bundle = bundles[language] ?? .main
        return NSLocalizedString(key, bundle: bundle, comment: comment)
    }
}

func appLocalizedString(_ key: String, comment: String) -> String {
    AppLanguage.localized(key, comment: comment)
}

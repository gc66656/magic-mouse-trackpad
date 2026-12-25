import SwiftUI

struct AboutView: View {
    @AppStorage(AppLanguage.preferenceKey) private var appLanguage: AppLanguage = .system

    private static let project = URL(string: "https://github.com/gc66656/magic-mouse-trackpad")!

    private var version: String {
        let info = Bundle.main
        let version = info.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let build = info.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return build.isEmpty || build == version ? version : "\(version) (\(build))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 86, height: 86)
                .accessibilityHidden(true)
            Text(appLocalizedString("Magic Mouse Trackpad", comment: "App name"))
                .font(.title2.weight(.semibold))
            Text(String(format: appLocalizedString("Version %@", comment: "About app version"), version))
                .foregroundStyle(.secondary)

            Link(destination: Self.project) {
                Label(appLocalizedString("View project on GitHub", comment: "GitHub project link"),
                      systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 5)

            Text(appLocalizedString("If this tool helped you, please consider giving the project a star on GitHub.", comment: "About GitHub star invitation"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(26)
        .frame(width: 350)
        .environment(\.locale, appLanguage.locale)
    }
}

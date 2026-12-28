import SwiftUI
import AppKit
import Combine

struct MouseSetup: View {
    static let completedKey = "mmt.setup.completed"
    let finish: (Bool) -> Void
    @State private var connected = false
    @State private var authorized = false
    @State private var intercepting = false
    @State private var preset = false
    @State private var result: AuthorMousePreset.Outcome?
    @ObservedObject private var mode = TrackpadModeController.shared
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private func t(_ key: String) -> String { appLocalizedString(key, comment: "Mouse setup") }

    private func refresh() {
        connected = MultitouchDeviceManager.shared.activeDeviceCount > 0
        authorized = AXIsProcessTrusted() && CGPreflightPostEventAccess()
        intercepting = authorized && SharedState.shared.accessibilityGranted && EventInterceptor.shared.isEnabled
    }

    private func status(_ symbol: String, _ label: String, _ ok: Bool) -> some View {
        HStack {
            Image(systemName: symbol).frame(width: 22)
            Text(t(label))
            Spacer()
            Label(t(ok ? "Ready" : "Pending"), systemImage: ok ? "checkmark.circle.fill" : "clock")
                .foregroundStyle(ok ? Color.green : Color.secondary)
        }
    }

    private var access: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(t("Connect your Magic Mouse, then allow Accessibility so the app can move the pointer, click and separate one-finger movement from two-finger scrolling."))
            VStack(spacing: 10) {
                status("magicmouse", "Mouse connected", connected)
                status("accessibility", "Accessibility", authorized)
                status("cursorarrow.motionlines", "Input control", intercepting)
            }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 14))
            if !connected {
                Button(t("Open Bluetooth settings")) {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
            }
            if !intercepting {
                Text(t("System Settings → Privacy & Security → Accessibility")).font(.headline)
                HStack {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 36, height: 36)
                    Text("Magic Mouse Trackpad").bold()
                    Spacer()
                    Text(t("Example")).font(.caption).foregroundStyle(.secondary)
                    Capsule().fill(Color.accentColor).frame(width: 34, height: 20)
                        .overlay(alignment: .trailing) { Circle().fill(.white).frame(width: 16, height: 16).padding(2) }
                        .accessibilityHidden(true)
                }.padding(10).background(.background, in: RoundedRectangle(cornerRadius: 10))
                Text(t("Turn on the switch for this app. If a previous copy has the same name, drag the current app from Finder into the list. Return here to check the result."))
                HStack {
                    Button(t("Open Accessibility")) {
                        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
                        _ = AXIsProcessTrustedWithOptions(options)
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }.buttonStyle(.borderedProminent)
                    Button(t("Show app in Finder")) {
                        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                    }
                }
                if authorized {
                    Text(t("If input control stays pending, check that the app is enabled. Retry after granting access."))
                    Button(t("Enable and retry")) {
                        AppSettings.shared.enabled = true
                        if SharedState.shared.accessibilityGranted {
                            EventInterceptor.shared.start()
                        }
                        refresh()
                    }
                }
            } else if !mode.isActive {
                Button(t("Enable Trackpad Mode")) { mode.toggle() }
            } else if connected {
                Label(t("Try sliding one finger to move the pointer and two to scroll."), systemImage: "hand.draw")
            }
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label(t("Pointer boost 1.80 · Touch gain 1213"), systemImage: "cursorarrow")
            Label(t("Tap to click, two-finger right-click and native scrolling with short swipe assist"), systemImage: "hand.tap")
            Label(t("Trackpad Mode and three-finger Space switching"), systemImage: "rectangle.3.group")
            Divider()
            Text(t("System mouse settings will also change")).font(.headline)
            Text(t("Tracking speed 1.5, acceleration on, natural scrolling off and two-finger Space switching off. This also changes click and swipe options."))
            if let result {
                Text(result.message).bold()
            } else {
                Text(t("Keep your settings to leave everything unchanged. You can apply the preset later in Advanced Settings.")).foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: preset ? "slider.horizontal.3" : "magicmouse.fill")
                    .font(.title).foregroundStyle(Color.accentColor)
                Text(t(preset ? "Use the author’s settings?" : "Mouse setup")).font(.title2.bold())
                Spacer()
                Text(preset ? "2 / 2" : "1 / 2").foregroundStyle(.secondary)
            }
            ScrollView {
                Group {
                    if preset { choices } else { access }
                }.frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                if result != nil {
                    Spacer()
                    Button(t("Done")) { finish(true) }.buttonStyle(.borderedProminent)
                } else if preset {
                    Button(t("Back")) { preset = false }
                    Spacer()
                    Button(t("Keep my settings")) { finish(true) }
                    Button(t("作者の設定を適用")) {
                        refresh()
                        if intercepting && connected { result = AuthorMousePreset.apply() }
                        else { preset = false }
                    }.buttonStyle(.borderedProminent)
                } else {
                    Button(t("Set up later")) { finish(false) }
                    Spacer()
                    Button(t("Continue")) { preset = true }
                        .buttonStyle(.borderedProminent).disabled(!connected || !intercepting)
                }
            }
        }.padding(24).frame(width: 530, height: 504)
        .onAppear(perform: refresh)
        .onReceive(timer) { _ in refresh() }
        .interactiveDismissDisabled()
    }
}

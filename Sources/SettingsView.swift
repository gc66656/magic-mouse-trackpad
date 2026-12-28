import SwiftUI

private func notifySettingsChanged() {
    NotificationCenter.default.post(name: .settingsChanged, object: nil)
}

extension View {
    /// @AppStorage の変更をバックエンド（TouchGestureManager / EventInterceptor）へ伝える。
    func notifyOnChange<V: Equatable>(of value: V) -> some View {
        self.onChange(of: value) { _, _ in notifySettingsChanged() }
    }
}

/// フェーズ3（2026-07-10 Figmaプロトタイプ反映）設定画面。DS(DesignSystem)のトークンのみを使い、直値は書かない。
/// メイン画面: 左=主要操作、右=タップ座標のライブ表示(常設)の2カラム。
/// 詳細設定: 「詳細設定」ボタンで内部state切り替えにより遷移する別ページ(単カラム、戻るボタンつき)。
struct SettingsView: View {
    @AppStorage(AppLanguage.preferenceKey) private var appLanguage: AppLanguage = .system
    // 一般
    @AppStorage(AppSettings.Key.enabled) private var enabled: Bool = true

    // ジェスチャー
    @AppStorage(AppSettings.Key.oneFingerTapEnabled) private var oneFingerTapEnabled: Bool = true
    @AppStorage(AppSettings.Key.tapAlwaysLeftClick) private var tapAlwaysLeftClick: Bool = false
    @AppStorage(AppSettings.Key.twoFingerTapEnabled) private var twoFingerTapEnabled: Bool = true
    @AppStorage(AppSettings.Key.threeFingerTapEnabled) private var threeFingerTapEnabled: Bool = false
    @ObservedObject private var macroRecorder = MacroRecorder.shared
    @AppStorage(AppSettings.Key.middleClickEnabled) private var middleClickEnabled: Bool = false
    @AppStorage(AppSettings.Key.threeFingerSpaceSwipe) private var threeFingerSpaceSwipe = true
    @AppStorage(AppSettings.Key.nativeScrollOnly) private var nativeScrollOnly = false
    @AppStorage(AppSettings.Key.shortScrollBoost) private var shortScrollBoost = false
    @AppStorage(AppSettings.Key.verticalScrollOnly) private var verticalScrollOnly: Bool = false
    @AppStorage(AppSettings.Key.rightZoneMinX) private var rightZoneMinX: Double = 0.6

    // 反応範囲
    @AppStorage(AppSettings.Key.zoneMinX) private var zoneMinX: Double = 0.0
    @AppStorage(AppSettings.Key.zoneMaxX) private var zoneMaxX: Double = 1.0
    @AppStorage(AppSettings.Key.zoneMinY) private var zoneMinY: Double = 0.75
    @AppStorage(AppSettings.Key.zoneMaxY) private var zoneMaxY: Double = 1.0

    // 感度
    @AppStorage(AppSettings.Key.tapMaxDuration) private var tapMaxDuration: Double = 0.25
    @AppStorage(AppSettings.Key.tapMaxStraightDistance) private var tapMaxStraightDistance: Double = 0.15
    @AppStorage(AppSettings.Key.tapMaxPathLength) private var tapMaxPathLength: Double = 0.18
    @AppStorage(AppSettings.Key.tapMaxVelocity) private var tapMaxVelocity: Double = 4.0
    @AppStorage(AppSettings.Key.tapMinFrames) private var tapMinFrames: Int = 2

    // 誤反応対策
    @AppStorage(AppSettings.Key.scrollVetoWindow) private var scrollVetoWindow: Double = 0.20
    @AppStorage(AppSettings.Key.buttonVetoWindow) private var buttonVetoWindow: Double = 0.10
    @AppStorage(AppSettings.Key.twoFingerSyncWindow) private var twoFingerSyncWindow: Double = 0.08

    // トラッキング速度ブースト
    @AppStorage(AppSettings.Key.pointerSpeedBoost) private var pointerSpeedBoost: Double = 0.0

    // 仮想トラックパッドモード
    @AppStorage(AppSettings.Key.trackpadModeGain) private var trackpadModeGain: Double = 1000.0

    @ObservedObject private var debugFeed = DebugFeed.shared
    @ObservedObject private var trackpadMode = TrackpadModeController.shared
    @State private var showDetailSettings = false
    @State private var zoneDetailExpanded = false
    @State private var presetResult: AuthorMousePreset.Outcome?
    @AppStorage(MouseGestureGuide.automaticDisplayKey) private var hideAutomaticGuide = false
    @State private var showGestureGuide = false
    @State private var showSetup = false
    @State private var guideAfterSetup = false
    @State private var checkedAutomaticGuide = false

    @State private var tap3ActionKind: BoundActionKind = AppSettings.shared.threeFingerTapAction.isTrackpadToggle ? .trackpadToggle : .macro
    /// トラックパッドモード切替に切り替えた際、録画済みマクロを失わないためのセッション内キャッシュ(3本指用)。
    @State private var cachedTap3MacroAction: ActionKind = {
        if case .macro = AppSettings.shared.threeFingerTapAction {
            return AppSettings.shared.threeFingerTapAction
        }
        return .macro([])
    }()

    /// 3本指タップに割り当てられる ActionKind の種別(設定UI用)。
    private enum BoundActionKind: String, CaseIterable, Identifiable {
        case macro
        case trackpadToggle
        var id: String { rawValue }

        var localizedTitle: String {
            switch self {
            case .macro: return appLocalizedString("マクロ", comment: "3本指タップの割り当て種別")
            case .trackpadToggle: return appLocalizedString("トラックパッドモード切替", comment: "3本指タップの割り当て種別")
            }
        }
    }

    /// MacroRecorder のセッションラベル(保存先の確定と録画中の相互排他に使う)
    private static let tap3MacroLabel = "tap3"

    private var tapMinFramesBinding: Binding<Double> {
        Binding(
            get: { Double(tapMinFrames) },
            set: { tapMinFrames = Int($0.rounded()) }
        )
    }

    /// 現在UserDefaultsに保存されているマクロのイベント数(録画セッション外の状態表示用)。
    private var savedMacroEventCount: Int {
        if case .macro(let events) = AppSettings.shared.threeFingerTapAction {
            return events.count
        }
        return 0
    }

    private var isRecordingTap3Macro: Bool {
        macroRecorder.isRecording && macroRecorder.sessionLabel == Self.tap3MacroLabel
    }

    /// 「先端から◯%」表現。zoneMinY=0.75 は先端から25%。
    private var frontDepthBinding: Binding<Double> {
        Binding(
            get: { 1.0 - zoneMinY },
            set: { zoneMinY = 1.0 - $0 }
        )
    }

    var body: some View {
        // タイトルバー・信号機ボタンは標準の.titledウィンドウ(GlassWindow.swift参照)に
        // OSが自動適用する。ここではガラス背景を与えるだけ。
        Group {
            if showDetailSettings {
                detailSettingsPage
            } else {
                mainPage
            }
        }
        // scroll edge effect(タイトルバー下ブラー)はタイトルバー領域に白帯を描くため
        // 無効化(2026-07-07)。ヘッダーまで透けるガラスを優先する。
        // GlassWindowのツールバー不使用とペアの設定(知見: liquid-glass-design-guideline)
        .hideTopScrollEdgeIfAvailable()
        .frame(width: DS.Layout.windowSize.width, height: DS.Layout.windowSize.height)
        // Figma node 4:179 の背景構造(2026-07-10確定): 全面ガラスではなく、
        // ガラスは縁8pxのリムとしてだけ見え、その内側に白プレート(角丸はDS.Plate.radius)を敷く。
        // プレートはタイトルバー領域の下まで届く(ignoresSafeArea)ため、
        // 信号機・タイトルはプレートの上に重なって見える。
        // プレートは白固定。フェードは縁からの距離ベース(2026-07-10改):
        // 縁がわずかに透ける白ベース(plateBase)の上に、縁からplateFadeWidthだけ
        // 引っ込めてblurした白コア(plateCore)を重ねる。中央はほぼ白(≈0.96)、
        // ごく縁の近くだけ下のglassEffectのブラーがふわっと滲む(Figmaの質感)。
        // 角丸はcontinuousでウィンドウ外側の角丸と同心にする(DS.Plate.radius参照)
        .background(
            ZStack {
                SwiftUI.Color.clear
                    .glassOrMaterial(in: Rectangle())
                RoundedRectangle(cornerRadius: DS.Plate.radius, style: .continuous)
                    .fill(DS.Color.plateBase)
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Plate.radius, style: .continuous)
                            .fill(DS.Color.plateCore)
                            .blur(radius: DS.Plate.fadeBlur)
                            .padding(DS.Plate.fadeWidth)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: DS.Plate.radius, style: .continuous))
                    .padding(DS.Plate.inset)
            }
            .ignoresSafeArea()
        )
        // ライブ表示は常時表示化(2026-07-10)にともない、トグルではなくウィンドウの
        // 表示/非表示に連動させる(ページを問わず、開いている間は常にフィード購読)。
        .onAppear {
            debugFeed.isActive = true
            if !checkedAutomaticGuide {
                checkedAutomaticGuide = true
                showSetup = !UserDefaults.standard.bool(forKey: MouseSetup.completedKey)
                guideAfterSetup = showSetup && !hideAutomaticGuide
                showGestureGuide = !showSetup && !hideAutomaticGuide
            }
        }
        .sheet(isPresented: $showSetup, onDismiss: {
            showGestureGuide = guideAfterSetup
            guideAfterSetup = false
        }) {
            MouseSetup { completed in
                if completed { UserDefaults.standard.set(true, forKey: MouseSetup.completedKey) }
                guideAfterSetup = guideAfterSetup && completed
                showSetup = false
            }
        }
        .sheet(isPresented: $showGestureGuide) {
            MouseGestureGuide(hideAutomaticGuide: $hideAutomaticGuide)
        }
        .onDisappear { debugFeed.isActive = false }
        .environment(\.locale, appLanguage.locale)
        .onChange(of: appLanguage) { _, _ in
            NotificationCenter.default.post(name: AppLanguage.didChange, object: nil)
        }
    }

    // MARK: - メイン画面(2カラム: 左=フラット行の主要操作 / 右=ライブ表示カード常設)
    // Figma node 4:179: Form/Sectionは使わず、白プレートの上に直接置くフラット構成。
    // セクションヘッダー・行背景・グループ枠・説明キャプションは置かない。

    // HStack の spacing は隣接ペアすべてに入るため、末尾に Spacer を置くと columnGap が
    // 2回分(44×2)効いて 328+44+264+44=680 > 636(=700-32-32) になり、はみ出した HStack が
    // 中央寄せされて左右余白が非対称になる(左≈18/右≈62)。子は2つだけに保つこと(2026-07-27)。
    private var mainPage: some View {
        HStack(alignment: .top, spacing: DS.Layout.columnGap) {
            ScrollView {
                leftColumn
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .padding(.bottom, DS.Space.s)
            }
            .frame(width: DS.Layout.mainColumnWidth)
            liveDisplayPanel
        }
        .padding(.leading, DS.Layout.contentLeading)
        .padding(.trailing, DS.Layout.contentTrailing)
        .padding(.top, DS.Layout.contentTop)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            toggleRow(appLocalizedString("有効にする", comment: "メイン設定トグル"), isOn: $enabled)
                .notifyOnChange(of: enabled)
            toggleRow(appLocalizedString("1本指タップで左/右クリック", comment: "メイン設定トグル"), isOn: $oneFingerTapEnabled)
                .notifyOnChange(of: oneFingerTapEnabled)
            toggleRow(appLocalizedString("タップは常に左クリック(右クリックは物理クリックのみ)", comment: "メイン設定トグル"), isOn: $tapAlwaysLeftClick)
                .notifyOnChange(of: tapAlwaysLeftClick)
            toggleRow(
                appLocalizedString(trackpadMode.isActive ? "2本指タップで右クリック" : "2本指タップで左クリック",
                                  comment: "Two-finger tap action"),
                isOn: $twoFingerTapEnabled
            )
                .notifyOnChange(of: twoFingerTapEnabled)
            toggleRow(appLocalizedString("2本指クリックでミドルクリック", comment: "メイン設定トグル"), isOn: $middleClickEnabled)
                .notifyOnChange(of: middleClickEnabled)
            toggleRow(appLocalizedString("縦方向のみにスクロール(横スクロール無効)", comment: "メイン設定トグル"), isOn: $verticalScrollOnly)
                .notifyOnChange(of: verticalScrollOnly)
            toggleRow(appLocalizedString("Native macOS scrolling only", comment: "Scroll mode toggle"), isOn: $nativeScrollOnly)
                .notifyOnChange(of: nativeScrollOnly)
            if nativeScrollOnly {
                toggleRow(appLocalizedString("Short swipe assist", comment: "Scroll assist"), isOn: $shortScrollBoost)
                    .notifyOnChange(of: shortScrollBoost)
            }

            if !tapAlwaysLeftClick {
                SliderRow(appLocalizedString("右クリックの開始位置", comment: "Main settings label"),
                          value: $rightZoneMinX, range: 0...1) { value in
                    String(format: appLocalizedString("%.0f%%", comment: "Percentage"), value * 100)
                }
                .notifyOnChange(of: rightZoneMinX)
            }

            // ボタンの文法は .bordered 1本に統一し、階層は controlSize だけで表す(2026-07-27)。
            // 「詳細設定」はページ遷移という主要アクションなので regular、録画/クリア等の
            // 副次アクションと周囲のトグル行は small に揃える(.borderedProminent は使わない)。
            Button { showSetup = true } label: {
                Label(appLocalizedString("Mouse setup", comment: "Setup guide"), systemImage: "checklist")
            }.buttonStyle(.bordered)
            HStack {
                Button {
                    showGestureGuide = true
                } label: {
                    Label(appLocalizedString("Gesture Guide", comment: "Gesture guide button"), systemImage: "questionmark.circle")
                }
                .buttonStyle(.bordered)
                Spacer()
                Button(appLocalizedString("詳細設定", comment: "詳細設定ページへの遷移ボタン")) {
                    showDetailSettings = true
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            }

            toggleRow(
                tap3ActionKind == .trackpadToggle
                    ? appLocalizedString("3本指ダブルタップで実行", comment: "メイン設定トグル")
                    : appLocalizedString("3本指タップで実行", comment: "メイン設定トグル"),
                isOn: $threeFingerTapEnabled)
                .notifyOnChange(of: threeFingerTapEnabled)
                .padding(.top, DS.Space.l)

            ViewThatFits(in: .horizontal) {
                threeFingerActionPicker
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize(horizontal: true, vertical: false)
                threeFingerActionPicker.pickerStyle(.menu)
            }
            .controlSize(.small)
            .onChange(of: tap3ActionKind) { _, newValue in
                switch newValue {
                case .trackpadToggle:
                    if case .macro = AppSettings.shared.threeFingerTapAction {
                        cachedTap3MacroAction = AppSettings.shared.threeFingerTapAction
                    }
                    AppSettings.shared.threeFingerTapAction = .toggleTrackpadMode
                case .macro:
                    AppSettings.shared.threeFingerTapAction = cachedTap3MacroAction
                }
            }

            if tap3ActionKind == .macro {
                HStack(spacing: DS.Space.s) {
                    Button(isRecordingTap3Macro
                           ? appLocalizedString("録画を停止して保存", comment: "マクロ録画ボタン")
                           : appLocalizedString("録画を開始", comment: "マクロ録画ボタン")) {
                        if isRecordingTap3Macro {
                            macroRecorder.stop()
                        } else {
                            macroRecorder.start(label: Self.tap3MacroLabel) { events in
                                AppSettings.shared.threeFingerTapAction = .macro(events)
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    // 別の録画セッションが動作中の場合は開始しない(保存先の混線防止)
                    .disabled(macroRecorder.isRecording && !isRecordingTap3Macro)
                    Button(appLocalizedString("クリア", comment: "マクロクリアボタン")) {
                        macroRecorder.clear()
                        AppSettings.shared.threeFingerTapAction = .macro([])
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(macroRecorder.isRecording || savedMacroEventCount == 0)
                }

                Text(isRecordingTap3Macro
                     ? String(format: appLocalizedString("録画中… %dイベント", comment: "マクロ録画中の件数表示"), macroRecorder.recordedEvents.count)
                     : String(format: appLocalizedString("登録済み：%dイベント", comment: "マクロ登録済み件数表示"), savedMacroEventCount))
                    .font(DS.Font.caption)
                    .foregroundColor(isRecordingTap3Macro ? DS.Color.debugFail : DS.Color.labelSecondary)
            }
        }
    }

    private var threeFingerActionPicker: some View {
        Picker(appLocalizedString("割り当て", comment: "Three-finger tap action"), selection: $tap3ActionKind) {
            ForEach(BoundActionKind.allCases) { kind in
                Text(kind.localizedTitle).tag(kind)
            }
        }
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.body)
            .foregroundColor(DS.Color.labelPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 「ラベル左寄せ + スイッチ右端」のフラット行(行高 DS.Layout.rowHeight)。
    private func toggleRow(_ label: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: DS.Space.s) {
            rowLabel(label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            Toggle(label, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(DS.Color.accent)
        }
        .frame(minHeight: DS.Layout.rowHeight)
    }

    /// 右カラム: 見出し + グレーカード(DS.Layout.liveCardSize固定・プレート内に収める)。
    /// カード内は上部に指の本数/座標、直近イベント、判定内訳の順でScrollView表示。
    private var liveDisplayPanel: some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                toggleRow(appLocalizedString("Switch spaces with three fingers", comment: "Space switching toggle"),
                          isOn: $threeFingerSpaceSwipe)
                    .notifyOnChange(of: threeFingerSpaceSwipe)
                caption(appLocalizedString("Three fingers replace the macOS two-finger space swipe. Turn it off in Mouse → More Gestures to keep two fingers for scrolling.", comment: "Space switching setup"))
                Button(appLocalizedString("システムのマウス設定を開く", comment: "Open system mouse settings"), action: openSystemMouseSettings)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
            .frame(width: DS.Layout.liveCardSize.width, alignment: .leading)

            Text(appLocalizedString("タップ座標のライブ表示", comment: "ライブ表示カードの見出し"))
                .font(DS.Font.sectionHeader)
                .foregroundColor(DS.Color.labelSecondary)
                .padding(.leading, DS.Space.m)

            ScrollView {
                debugContent
                    .padding(DS.Space.m)
            }
            .scrollContentBackground(.hidden)
            .frame(width: DS.Layout.liveCardSize.width)
            .frame(maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.card)
                    .fill(DS.Color.cardFill)
            )
        }
    }

    // MARK: - 詳細設定ページ(単カラム、戻るボタンつき)

    private var detailSettingsPage: some View {
        VStack(spacing: 0) {
            detailHeader
            detailForm
        }
    }

    private var detailHeader: some View {
        HStack(spacing: DS.Space.s) {
            Button {
                showDetailSettings = false
            } label: {
                // アイコンはページ見出しと同格(13pt/semibold)に揃える
                Image(systemName: "chevron.left")
                    .font(DS.Font.pageTitle)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Text(appLocalizedString("詳細設定", comment: "詳細設定ページの見出し"))
                .font(DS.Font.pageTitle)
                .foregroundColor(DS.Color.labelPrimary)

            Spacer()
        }
        // 下の Form(.grouped) のセクション見出し・行の実効インセット
        // (DS.Layout.formBuiltInInset=30) は formInsetCompensation で contentLeading まで
        // 押し出してあるので、ヘッダーも同じ値を使えば戻るボタンの枠の左端が
        // セクション見出し・行ラベル・メイン画面の行ラベルと同じ 32pt に揃う
        // (@2xキャプチャの画素実測で確認・2026-07-28)
        .padding(.leading, DS.Layout.contentLeading)
        .padding(.trailing, DS.Layout.contentTrailing)
        // 上余白はメイン画面と同じ contentTop(8)。ページ種別ごとにトークンを分けず1本に統一
        .padding(.top, DS.Layout.contentTop)
        .padding(.bottom, DS.Space.xs)
    }

    private var systemMouseSettings: some View {
        TimelineView(.periodic(from: .now, by: 2)) { _ in
            let global = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain) ?? [:]
            let mouse = UserDefaults.standard.persistentDomain(forName: "com.apple.driver.AppleBluetoothMultitouch.mouse")
            let unreadable = appLocalizedString("取得できません", comment: "Unavailable setting")
            let speed = (global["com.apple.mouse.scaling"] as? NSNumber).map {
                $0.doubleValue.formatted(.number.precision(.fractionLength(0...2)))
            } ?? unreadable
            let linear = (global["com.apple.mouse.linear"] as? NSNumber)?.boolValue ?? false
            let natural = (global["com.apple.swipescrolldirection"] as? NSNumber)?.boolValue ?? true
            VStack(spacing: DS.Space.s) {
                LabeledContent(appLocalizedString("マウスのバッテリー", comment: "Mouse battery"),
                               value: BatteryMonitor.mouseBatteryPercent().map { "\($0)%" } ?? unreadable)
                LabeledContent(appLocalizedString("システムの軌跡速度", comment: "System tracking speed"), value: speed)
                LabeledContent(appLocalizedString("ポインタ加速", comment: "Pointer acceleration"), value: systemToggleValue(!linear))
                LabeledContent(appLocalizedString("ナチュラルスクロール", comment: "Natural scrolling"), value: systemToggleValue(natural))
                LabeledContent(appLocalizedString("副ボタンのクリック", comment: "Secondary click"),
                               value: (mouse?["MouseButtonMode"] as? String).map { systemToggleValue($0 != "OneButton") } ?? unreadable)
                LabeledContent(appLocalizedString("Native two-finger space switching", comment: "System mouse setting"),
                               value: (mouse?["MouseTwoFingerHorizSwipeGesture"] as? NSNumber).map { systemToggleValue($0.intValue != 0) } ?? unreadable)
                LabeledContent(appLocalizedString("スクロールの慣性", comment: "Scroll inertia"),
                               value: (mouse?["MouseMomentumScroll"] as? NSNumber).map { systemToggleValue($0.boolValue) } ?? unreadable)
                LabeledContent(appLocalizedString("ダブルクリックの間隔", comment: "Double-click interval"),
                               value: NSEvent.doubleClickInterval.formatted(.number.precision(.fractionLength(2))) + " s")
            }
        }
    }

    private func openSystemMouseSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Mouse-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private func systemToggleValue(_ enabled: Bool) -> String {
        enabled ? appLocalizedString("オン", comment: "On") : appLocalizedString("オフ", comment: "Off")
    }

    private var detailForm: some View {
        Form {
            Section(header: sectionHeader(appLocalizedString("Language", comment: "Language section"))) {
                Picker(appLocalizedString("App language", comment: "App language picker"), selection: $appLanguage) {
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.title).tag(language)
                    }
                }
                .id(appLanguage)
            }

            Section(header: sectionHeader(appLocalizedString("作者のおすすめ設定", comment: "Author-recommended settings"))) {
                caption(appLocalizedString("作者が使用する感度、ジェスチャー、macOSのマウス設定を適用します。", comment: "Preset description"))
                caption(appLocalizedString("Apply the author’s pointer and touch speeds, native scrolling with short swipe assist, and three-finger Space switching. This also changes system mouse settings and turns off two-finger Space switching.", comment: "Recommended gesture settings"))
                Button(appLocalizedString("作者の設定を適用", comment: "Apply author preset")) {
                    presetResult = AuthorMousePreset.apply()
                }
                .buttonStyle(.borderedProminent)
                if let presetResult {
                    caption(presetResult.message)
                }
            }

            Section(header: sectionHeader(appLocalizedString("macOSのマウス設定", comment: "System mouse settings"))) {
                systemMouseSettings
                Button(appLocalizedString("システムのマウス設定を開く", comment: "Open system mouse settings"), action: openSystemMouseSettings)
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Section(header: sectionHeader(appLocalizedString("タップに反応する範囲", comment: "詳細設定セクション見出し"))) {
                // 値カラムは「数値+単位」だけに保つ(方向はラベルが持っている)。
                // ローカライズ不要な純数値フォーマットにして、どの言語でも1行に収める(2026-07-28)
                SliderRow(appLocalizedString("先端側の反応範囲", comment: "詳細設定スライダーラベル"), value: frontDepthBinding, range: 0.05...1.0) {
                    String(format: "%.0f%%", $0 * 100)
                }
                .notifyOnChange(of: zoneMinY)
                caption(appLocalizedString("マウス表面の先端(指先側)からこの割合までをタップに反応させます。初期値は25%です", comment: "詳細設定キャプション"))

                Toggle(appLocalizedString("詳細設定を表示", comment: "反応範囲の詳細表示トグル"), isOn: $zoneDetailExpanded)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .tint(DS.Color.accent)
                if zoneDetailExpanded {
                    SliderRow(appLocalizedString("左右: 左端", comment: "詳細設定スライダーラベル"), value: $zoneMinX, range: 0...1) { String(format: "%.0f%%", $0 * 100) }
                        .notifyOnChange(of: zoneMinX)
                    SliderRow(appLocalizedString("左右: 右端", comment: "詳細設定スライダーラベル"), value: $zoneMaxX, range: 0...1) { String(format: "%.0f%%", $0 * 100) }
                        .notifyOnChange(of: zoneMaxX)
                    SliderRow(appLocalizedString("前後: 手前端", comment: "詳細設定スライダーラベル"), value: $zoneMinY, range: 0...1) { String(format: "%.0f%%", $0 * 100) }
                        .notifyOnChange(of: zoneMinY)
                    SliderRow(appLocalizedString("前後: 先端", comment: "詳細設定スライダーラベル"), value: $zoneMaxY, range: 0...1) { String(format: "%.0f%%", $0 * 100) }
                        .notifyOnChange(of: zoneMaxY)
                    caption(appLocalizedString("0%=左端・手前(手首側)、100%=右端・先端(指先側)。「前後: 手前端」は上の「先端側の反応範囲」と連動します", comment: "詳細設定キャプション"))
                    Button(appLocalizedString("反応範囲を初期設定に戻す", comment: "リセットボタン")) {
                        AppSettings.shared.resetZoneToDefaults()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Section(header: sectionHeader(appLocalizedString("タップ判定のきびしさ", comment: "詳細設定セクション見出し"))) {
                SliderRow(appLocalizedString("タップの最長時間", comment: "詳細設定スライダーラベル"), value: $tapMaxDuration, range: 0.05...0.5) { String(format: appLocalizedString("%.2f秒", comment: "秒数"), $0) }
                    .notifyOnChange(of: tapMaxDuration)
                SliderRow(appLocalizedString("位置ズレの許容量", comment: "詳細設定スライダーラベル"), value: $tapMaxStraightDistance, range: 0.01...0.3) { String(format: "%.2f", $0) }
                    .notifyOnChange(of: tapMaxStraightDistance)
                SliderRow(appLocalizedString("動きの合計の許容量", comment: "詳細設定スライダーラベル"), value: $tapMaxPathLength, range: 0.01...0.3) { String(format: "%.2f", $0) }
                    .notifyOnChange(of: tapMaxPathLength)
                SliderRow(appLocalizedString("動きの速さの許容量", comment: "詳細設定スライダーラベル"), value: $tapMaxVelocity, range: 0.2...8.0) { String(format: "%.1f", $0) }
                    .notifyOnChange(of: tapMaxVelocity)
                SliderRow(appLocalizedString("最短の接触フレーム数", comment: "詳細設定スライダーラベル"), value: tapMinFramesBinding, range: 1...10) { String(format: "%.0f", $0) }
                    .notifyOnChange(of: tapMinFrames)
                caption(appLocalizedString("それぞれ右に動かすほど反応しやすくなります(最短接触フレーム数のみ左に動かすほど反応しやすい)。反応しやすいほどスクロールとの誤反応は増えます", comment: "詳細設定キャプション"))
                Button(appLocalizedString("タップ判定を初期設定に戻す", comment: "リセットボタン")) {
                    AppSettings.shared.resetSensitivityToDefaults()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Section(header: sectionHeader(appLocalizedString("誤反応の防止", comment: "詳細設定セクション見出し"))) {
                SliderRow(appLocalizedString("スクロール後の待ち時間", comment: "詳細設定スライダーラベル"), value: $scrollVetoWindow, range: 0...1.0) { String(format: appLocalizedString("%.2f秒", comment: "秒数"), $0) }
                    .notifyOnChange(of: scrollVetoWindow)
                SliderRow(appLocalizedString("クリック後の待ち時間", comment: "詳細設定スライダーラベル"), value: $buttonVetoWindow, range: 0...0.5) { String(format: appLocalizedString("%.2f秒", comment: "秒数"), $0) }
                    .notifyOnChange(of: buttonVetoWindow)
                SliderRow(appLocalizedString("2本指の同時判定時間", comment: "詳細設定スライダーラベル"), value: $twoFingerSyncWindow, range: 0.02...0.2) { String(format: appLocalizedString("%.2f秒", comment: "秒数"), $0) }
                    .notifyOnChange(of: twoFingerSyncWindow)
                caption(appLocalizedString("スクロールや物理クリックの直後は、この時間だけタップを無視して誤クリックを防ぎます。2本指の同時判定時間は、2本の指のタッチ開始がこの時間内に収まったとき2本指タップとみなす設定です", comment: "詳細設定キャプション"))
                Button(appLocalizedString("誤反応の防止を初期設定に戻す", comment: "リセットボタン")) {
                    AppSettings.shared.resetVetoToDefaults()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Section(header: sectionHeader(appLocalizedString("カーソル速度ブースト", comment: "詳細設定セクション見出し"))) {
                SliderRow(appLocalizedString("軌跡の速さ", comment: "詳細設定スライダーラベル"), value: $pointerSpeedBoost, range: 0...9.0) {
                    $0 <= 0 ? appLocalizedString("オフ", comment: "カーソル速度ブーストのオフ表示") : String(format: "x%.1f", $0)
                }
                .notifyOnChange(of: pointerSpeedBoost)
                caption(appLocalizedString("システム設定の上限(3.0)を超えてカーソルの軌跡速度を上げます。オフにする、またはアプリを終了すると元の速度に戻ります。システム設定の「マウス」を開くと一時的に上書きされることがあります", comment: "詳細設定キャプション"))
            }

            Section(header: sectionHeader(appLocalizedString("トラックパッドモード", comment: "詳細設定セクション見出し"))) {
                SliderRow(appLocalizedString("移動ゲイン", comment: "詳細設定スライダーラベル"), value: $trackpadModeGain, range: 200...3000) { String(format: "%.0f", $0) }
                    .notifyOnChange(of: trackpadModeGain)
                caption(appLocalizedString("マウス表面のなぞりをカーソル移動に変換する際の倍率です。3本指ダブルタップ、または下のボタンでモードのON/OFFを切り替えます", comment: "詳細設定キャプション"))
                Button(trackpadMode.isActive
                       ? appLocalizedString("今すぐOFFにする", comment: "トラックパッドモード切替ボタン")
                       : appLocalizedString("今すぐONにする", comment: "トラックパッドモード切替ボタン")) {
                    TrackpadModeController.shared.toggle()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Section {
                Button(appLocalizedString("すべての設定を既定値に戻す", comment: "全設定リセットボタン")) {
                    AppSettings.shared.resetAllToDefaults()
                    // @AppStorageは自動追従するが、tap3ActionKindは@Stateのため
                    // UserDefaultsの直接変更(removeObject)を検知できず取り残される
                    tap3ActionKind = AppSettings.shared.threeFingerTapAction.isTrackpadToggle ? .trackpadToggle : .macro
                    if case .macro = AppSettings.shared.threeFingerTapAction {
                        cachedTap3MacroAction = AppSettings.shared.threeFingerTapAction
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        // Form(.grouped) のセクション見出しが持つ左右インセット(formBuiltInInset)を、
        // メイン画面と同じ contentLeading/Trailing まで押し出す(Form の構造自体は変えない)
        .padding(.horizontal, DS.Layout.formInsetCompensation)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(DS.Font.sectionHeader)
            .foregroundColor(DS.Color.labelSecondary)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(DS.Font.caption)
            .foregroundColor(DS.Color.labelSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// ライブ表示カードの中身(11pt/secondary基調・値はmonospaced)。
    /// 上部=指の本数(左)+座標(右)、中央=直近イベント、下部=判定内訳。
    private var debugContent: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            VStack(alignment: .leading, spacing: 4) {
                Text(String(format: appLocalizedString("Confirmed contacts: %d · Raw rows: %d", comment: "Live mouse input"),
                            debugFeed.currentFingerCount, debugFeed.rawContactCount))
                Text(String(format: appLocalizedString("左から%.0f%% 手前から%.0f%%", comment: "座標(%)"),
                            debugFeed.latestTouchX * 100, debugFeed.latestTouchY * 100))
            }
            .font(DS.Font.caption)
            .foregroundColor(DS.Color.labelSecondary)

            Divider()

            Text(appLocalizedString("直近のイベント", comment: "ライブ表示見出し"))
                .font(DS.Font.caption)
                .foregroundColor(DS.Color.labelSecondary)
            ForEach(debugFeed.recentEvents) { event in
                Text(event.text)
                    .font(DS.Font.caption)
                    .foregroundColor(DS.Color.labelPrimary)
            }

            Divider()

            Text(appLocalizedString("直近のタップ試行の判定内訳", comment: "ライブ表示見出し"))
                .font(DS.Font.caption)
                .foregroundColor(DS.Color.labelSecondary)
            if debugFeed.lastAttempt.isEmpty {
                Text(appLocalizedString("(まだ試行なし)", comment: "ライブ表示: 判定内訳が空のときの表示"))
                    .font(DS.Font.caption)
                    .foregroundColor(DS.Color.labelSecondary)
            } else {
                ForEach(debugFeed.lastAttempt) { condition in
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        HStack(spacing: DS.Space.xs) {
                            Text(condition.passed ? "✓" : "✗")
                                .font(DS.Font.caption)
                                .foregroundColor(condition.passed ? DS.Color.debugPass : DS.Color.debugFail)
                            Text(condition.label)
                                .font(DS.Font.caption)
                                .foregroundColor(DS.Color.labelPrimary)
                        }
                        Text("\(condition.actual) / \(condition.threshold)")
                            .font(DS.Font.value)
                            .foregroundColor(DS.Color.labelSecondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

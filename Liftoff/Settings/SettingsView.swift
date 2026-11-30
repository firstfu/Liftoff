//
//  SettingsView.swift
//  Liftoff
//
//  設定視窗的內容：一般、觸發方式、外觀、視窗預覽、佈局。
//  跑在獨立的設定 process（見 `SettingsProcess.swift`）：選項直接綁定 AppSettings，寫進 UserDefaults 後
//  主程式以 KVO 收到並套用；改版面、備份等只有主程式能做的事經由 `SettingsContext` 請主程式執行。
//

import SwiftUI
import UniformTypeIdentifiers

/// 設定視窗的分頁；順序即側邊欄順序。
private enum SettingsPane: CaseIterable, Identifiable {
    case general, trigger, appearance, preview, layout

    var id: Self { self }

    /// 與字串目錄既有的 key 相同，沿用原本的 13 語言翻譯。
    /// 用 `LocalizedStringResource` 而非 `LocalizedStringKey`：視窗標題要在 SwiftUI 之外轉成 String
    var title: LocalizedStringResource {
        switch self {
        case .general: "一般"
        case .trigger: "觸發方式"
        case .appearance: "外觀"
        case .preview: "視窗預覽"
        case .layout: "佈局"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .trigger: "hand.tap.fill"
        case .appearance: "paintpalette.fill"
        case .preview: "rectangle.on.rectangle"
        case .layout: "square.grid.3x3.fill"
        }
    }

    /// 圖示底色：仿「系統設定」每個項目一個顏色，掃一眼就能分辨
    var tint: Color {
        switch self {
        case .general: .gray
        case .trigger: .blue
        case .appearance: .pink
        case .preview: .purple
        case .layout: .orange
        }
    }
}

/// 側邊欄的圖示：彩色圓角方塊＋白色符號，與 macOS「系統設定」同款。
private struct SettingsIconTile: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 24

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.54, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.27, style: .continuous))
    }
}

/// 設定視窗：仿 macOS 26「系統設定」的側邊欄＋分組表單版型，而不是舊式的工具列分頁。
struct SettingsView: View {
    let context: SettingsContext
    /// 目前分頁標題改變時呼叫（含第一次出現），由 `SettingsWindowController` 設成視窗標題。
    /// 為什麼要回呼：`NSHostingController` 不會把 navigationTitle 帶到 NSWindow，視窗會顯示「未命名」
    var onTitleChange: (String) -> Void = { _ in }
    @State private var selection: SettingsPane = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $selection) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    SettingsIconTile(symbol: pane.symbol, tint: pane.tint)
                }
                .padding(.vertical, 2)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .navigationTitle(Text(selection.title))
        }
        .frame(width: 760, height: 620)
        .onChange(of: selection, initial: true) { _, pane in
            onTitleChange(String(localized: pane.title))
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .general: GeneralSettings(context: context, settings: context.settings)
        case .trigger: TriggerSettings(context: context, settings: context.settings)
        case .appearance: AppearanceSettings(settings: context.settings)
        case .preview: PreviewSettings(settings: context.settings, permissions: context.permissions)
        case .layout: LayoutSettings(context: context, settings: context.settings)
        }
    }
}

// MARK: - 一般

private struct GeneralSettings: View {
    let context: SettingsContext
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                AboutHeader(onQuit: context.quitLiftoff)
            }
            Section {
                Toggle("登入時自動啟動", isOn: $settings.launchAtLogin)
                Toggle("在 Dock 顯示圖示（點一下打開啟動台）", isOn: $settings.showsDockIcon)
                Toggle("在選單列顯示圖示", isOn: $settings.showsMenuBarIcon)
            }
            Section {
                Picker("顯示在", selection: $settings.displayTarget) {
                    Text("游標所在的螢幕").tag(DisplayTarget.mouse)
                    Text("主螢幕").tag(DisplayTarget.primary)
                }
                Toggle("再次打開時回到上次的頁面", isOn: $settings.remembersPage)
            }
            if !settings.showsDockIcon && !settings.showsMenuBarIcon {
                Section {
                    Label("Dock 與選單列都不會顯示 Liftoff。之後要改設定，打開啟動台後按右上角的齒輪，或點啟動台裡的 Liftoff 圖示。", systemImage: "info.circle")
                        .foregroundStyle(.secondary)
                }
            }
            Section("關於") {
                // 「檢查更新…」單獨放這一列：放進底下那排連結按鈕，俄文會被截斷
                HStack {
                    if let version = settings.availableUpdateVersion {
                        Label("有新版本：\(version)", systemImage: "arrow.down.circle.fill")
                            .foregroundStyle(.tint)
                    }
                    Spacer()
                    Button("檢查更新…", action: context.checkForUpdates)
                }
                Picker("自動更新", selection: $settings.updateMode) {
                    Text("下載並安裝").tag(AppSettings.UpdateMode.install)
                    Text("只通知我").tag(AppSettings.UpdateMode.notify)
                    Text("關閉").tag(AppSettings.UpdateMode.off)
                }
                Text("只會向 GitHub 查詢最新版本並下載更新，不送出任何資料；關閉後除非你按「檢查更新」，Liftoff 不會連網。")
                    .font(.footnote).foregroundStyle(.secondary)
                if settings.autoChecksForUpdates && settings.autoInstallsUpdates {
                    Text("新版本下載後，會在你一段時間沒使用時自動重新啟動 Liftoff 完成安裝。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                HStack {
                    Button("回報問題…") { AppInfo.open(AppInfo.reportProblemURL) }
                    Spacer()
                    Button("官網") { AppInfo.open(AppInfo.website) }
                    Button("GitHub") { AppInfo.open(AppInfo.repository) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// 一般頁最上方的 App 識別卡：圖示＋名稱＋版本（仿系統設定頂端的帳號卡），取代原本「關於」裡一行純文字的版本號。
/// 右側的「結束 Liftoff」：選單列圖示被瀏海遮住或關掉時，更新前要先結束舊版只能開活動監視器（issue #14）。
private struct AboutHeader: View {
    var onQuit: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Liftoff").font(.title3.bold())
                Text(verbatim: AppInfo.versionDescription)
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("結束 Liftoff", action: onQuit)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 觸發方式

private struct TriggerSettings: View {
    let context: SettingsContext
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section("快速鍵") {
                LabeledContent("打開/收起啟動台") {
                    HotKeyRecorder(combo: $settings.hotKey, onRecordingChange: context.setHotKeyRecording)
                }
                if !context.hotKeyRegistered {
                    Label("這組快速鍵已被其他 App 占用，請換一組。", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
            }
            Section("觸控板") {
                Toggle("拇指與三指捏合打開、張開收起", isOn: $settings.pinchGesture)
                    .disabled(!TrackpadGesture.shared.isAvailable)
                if settings.pinchGesture {
                    Text("開啟時會自動關閉系統的捏合手勢（「App」），關閉或結束 Liftoff 時還原。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Toggle("啟動台開著時不讓四指左右滑動切換桌面", isOn: $settings.blocksSpaceSwipe)
                if settings.blocksSpaceSwipe {
                    Text("需要「輔助使用」權限，沒有授權時不會生效。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("熱角") {
                Picker("游標移到螢幕角落時打開", selection: $settings.hotCorner) {
                    Text("關閉").tag(HotCorner.none)
                    Text("左上角").tag(HotCorner.topLeft)
                    Text("右上角").tag(HotCorner.topRight)
                    Text("左下角").tag(HotCorner.bottomLeft)
                    Text("右下角").tag(HotCorner.bottomRight)
                }
            }
            Section("其他") {
                LabeledContent("Dock 圖示") { Text("點一下打開或收起") }
                LabeledContent("捷徑 / 腳本") {
                    Text("open liftoff://toggle").font(.system(.body, design: .monospaced)).textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// 系統觸控板捏合手勢（「App」／啟動台）的讀取與開關。
///
/// 我們的捏合手勢開啟時會關掉系統的，避免兩者同時觸發；關閉或結束 App 時還原成使用者原本的值。
/// 實測只改觸控板 domain 不夠：Dock 另看 `com.apple.dock` 的 `showLaunchpadGestureEnabled`，
/// 系統設定切換「App」時三處一起改，我們也得照做才會真的失效。
enum SystemGesture {
    /// 一個要改的系統偏好設定：關閉值與「沒設定過時」的預設值
    private struct Pref {
        let domain: String, key: String, off: Int, fallback: Int
        var id: String { "\(domain)|\(key)" }
    }

    private static let prefs: [Pref] = {
        // 內建觸控板與「藏在藍牙驅動」的外接觸控板各一份
        let trackpad = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"].flatMap { domain in
            ["TrackpadFourFingerPinchGesture", "TrackpadFiveFingerPinchGesture"].map { Pref(domain: domain, key: $0, off: 0, fallback: 2) }
        }
        return trackpad + [Pref(domain: "com.apple.dock", key: "showLaunchpadGestureEnabled", off: 0, fallback: 1)]
    }()
    /// 備份原值的 key（存在 Liftoff 自己的 UserDefaults；有值＝目前由我們代為關閉中）
    private static let backupKey = "systemPinchBackup"

    /// 讀目前值；沒設定過視為系統預設（開啟）
    private static func current(_ pref: Pref) -> Int {
        CFPreferencesCopyAppValue(pref.key as CFString, pref.domain as CFString) as? Int ?? pref.fallback
    }

    /// 系統捏合手勢是否仍有任何一處開著（開著就會與我們的手勢同時觸發）
    static var systemPinchEnabled: Bool {
        prefs.contains { current($0) != $0.off }
    }

    /// 關掉系統捏合手勢，並備份原值供 `restoreSystemPinch()` 還原。
    /// 已備份過就只補上缺的項目，不覆蓋（否則會把「已關閉」的值當成原值而永遠還原不回去）。
    static func disableSystemPinch() {
        guard systemPinchEnabled else { return }
        var backup = UserDefaults.standard.dictionary(forKey: backupKey) as? [String: Int] ?? [:]
        for pref in prefs where backup[pref.id] == nil {
            backup[pref.id] = current(pref)
        }
        UserDefaults.standard.set(backup, forKey: backupKey)
        write { $0.off }
    }

    /// 還原成備份的原值；沒有備份代表不是我們關的，什麼都不動。
    static func restoreSystemPinch() {
        guard let backup = UserDefaults.standard.dictionary(forKey: backupKey) as? [String: Int] else { return }
        write { backup[$0.id] ?? $0.fallback }
        UserDefaults.standard.removeObject(forKey: backupKey)
    }

    /// 寫入所有偏好設定並讓它即時生效：
    /// `activateSettings -u` 通知觸控板驅動重讀設定，重啟 Dock 讓它重讀 `showLaunchpadGestureEnabled`。
    private static func write(_ value: (Pref) -> Int) {
        for pref in prefs {
            let number = value(pref)
            // Dock 的開關是 Bool，觸控板的是數字（0 關、2 開），型別照系統設定寫入
            let object: CFPropertyList = pref.domain == "com.apple.dock" ? (number != 0) as CFBoolean : number as CFNumber
            CFPreferencesSetAppValue(pref.key as CFString, object, pref.domain as CFString)
        }
        Set(prefs.map(\.domain)).forEach { CFPreferencesAppSynchronize($0 as CFString) }
        run("/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings", ["-u"])
        run("/usr/bin/killall", ["Dock"])
    }

    /// 同步執行外部指令（結束 App 時呼叫也要等它跑完，否則行程先退出就沒套用）
    private static func run(_ path: String, _ arguments: [String]) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = arguments
        try? task.run()
        task.waitUntilExit()
    }

    static func openTrackpadSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")!)
    }
}

// MARK: - 外觀

private struct AppearanceSettings: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                Picker("顯示方式", selection: $settings.displayMode) {
                    Text("全螢幕").tag(DisplayMode.fullScreen)
                    Text("視窗").tag(DisplayMode.window)
                }
                .pickerStyle(.segmented)
                if settings.displayMode == .window {
                    Picker("視窗外觀", selection: $settings.windowAppearance) {
                        Text("跟隨系統").tag(IconAppearance.system)
                        Text("淺色").tag(IconAppearance.light)
                        Text("深色").tag(IconAppearance.dark)
                    }
                }
            }
            Section("格線") {
                Stepper("每頁欄數：\(settings.columns)", value: $settings.columns, in: 4...12)
                Stepper("每頁列數：\(settings.rows)", value: $settings.rows, in: 3...8)
                LabeledContent("圖示大小") {
                    Slider(value: $settings.iconScale, in: 0.6...1.4) { Text("圖示大小") }
                        .labelsHidden()
                }
                Toggle("緊湊版面（減少四周留白）", isOn: $settings.compactMargins)
                Toggle("為打開的應用程式顯示指示燈", isOn: $settings.showsRunningIndicator)
            }
            Section("App 名稱") {
                Toggle("顯示名稱", isOn: $settings.showsLabels)
                LabeledContent("字級：\(Int(settings.labelFontSize)) pt") {
                    Slider(value: $settings.labelFontSize, in: 10...18, step: 1) { Text("字級") }
                        .labelsHidden()
                }
                .disabled(!settings.showsLabels)
                Picker("文字顏色", selection: $settings.labelColor) {
                    Text("依背景自動").tag(LabelColorMode.auto)
                    Text("白色").tag(LabelColorMode.light)
                    Text("黑色").tag(LabelColorMode.dark)
                }
                Picker("圖示樣式", selection: $settings.iconAppearance) {
                    Text("跟隨系統").tag(IconAppearance.system)
                    Text("淺色").tag(IconAppearance.light)
                    Text("深色").tag(IconAppearance.dark)
                }
            }
            Section("背景") {
                Picker("樣式", selection: $settings.backgroundStyle) {
                    Text("模糊桌布（最省電）").tag(BackgroundStyle.wallpaper)
                    Text("即時模糊（透出視窗）").tag(BackgroundStyle.liveBlur)
                    Text("自選圖片").tag(BackgroundStyle.customImage)
                    Text("內建背景").tag(BackgroundStyle.preset)
                }
                if settings.backgroundStyle == .preset {
                    PresetPicker(selection: $settings.presetWallpaper)
                }
                if settings.backgroundStyle == .customImage {
                    LabeledContent("圖片") {
                        HStack {
                            Text(settings.customImagePath.map(WallpaperLibrary.displayName) ?? String(localized: "未選擇"))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Button("選擇…") { chooseImage() }
                        }
                    }
                    .dropDestination(for: URL.self) { urls, _ in
                        guard let url = urls.first, UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true else { return false }
                        return useImage(url)
                    }
                    .help(Text("也可以直接把圖片拖到這一列"))
                    if let path = settings.customImagePath, !FileManager.default.fileExists(atPath: path) {
                        Text("找不到這張圖片，請重新選擇")
                            .foregroundStyle(.red)
                    }
                }
                if settings.backgroundStyle != .liveBlur {
                    // 內建背景是平滑漸層，模糊沒有可見效果
                    if settings.backgroundStyle != .preset {
                        LabeledContent("模糊程度") {
                            Slider(value: $settings.blurRadius, in: 0...100) { Text("模糊程度") }.labelsHidden()
                        }
                    }
                    LabeledContent("變暗程度") {
                        Slider(value: $settings.dimming, in: 0...0.8) { Text("變暗程度") }.labelsHidden()
                    }
                }
                Toggle("蓋住 Dock 與選單列", isOn: $settings.coversDock)
                    .disabled(settings.displayMode == .window)
            }
            Section {
                Button("還原預設外觀") { settings.resetAppearance() }
            }
        }
        .formStyle(.grouped)
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            useImage(url)
        }
    }

    /// 把圖片複製進 App 的桌布資料夾並設為背景，再清掉舊的副本。
    /// - Parameter url: 使用者選的或拖進來的圖片
    /// - Returns: 成功為 true；不是可讀的圖片時為 false（設定維持原樣）
    @discardableResult
    private func useImage(_ url: URL) -> Bool {
        do {
            let copy = try WallpaperLibrary.importImage(from: url)
            settings.customImagePath = copy.path
            WallpaperLibrary.removeUnused(keeping: copy.path)
            return true
        } catch {
            Log.ui.error("自選背景圖複製失敗：\(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}

/// 內建背景的縮圖選擇器：一排排小色塊，選中的加上強調色外框。
private struct PresetPicker: View {
    @Binding var selection: String

    /// 縮圖只畫一次（10 張 120×76，共約 360KB），設定頁重繪時不必重畫
    private static let thumbnails: [String: CGImage] = Dictionary(uniqueKeysWithValues: WallpaperPreset.all.compactMap { preset in
        preset.render(width: 120, height: 76).map { (preset.id, $0) }
    })

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
            ForEach(WallpaperPreset.all) { preset in
                let selected = preset.id == WallpaperPreset.named(selection).id
                Button { selection = preset.id } label: {
                    Group {
                        if let image = Self.thumbnails[preset.id] {
                            Image(decorative: image, scale: 2).resizable()
                        } else {
                            Color.gray
                        }
                    }
                    .aspectRatio(120.0 / 76, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: selected ? 2.5 : 1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 視窗預覽

private struct PreviewSettings: View {
    @Bindable var settings: AppSettings
    let permissions: Permissions

    var body: some View {
        Form {
            Section {
                Toggle("游標停在執行中的 App 上時顯示視窗縮圖", isOn: $settings.windowPreview)
                LabeledContent("顯示延遲：\(settings.previewDelay, format: .number.precision(.fractionLength(1))) 秒") {
                    Slider(value: $settings.previewDelay, in: 0.1...1.5, step: 0.1) { Text("延遲") }.labelsHidden()
                }
                .disabled(!settings.windowPreview)
                Text("也可以用方向鍵選到 App 後按空白鍵預覽；點縮圖直接切換到該視窗。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section("權限") {
                PermissionRow(
                    title: "螢幕錄製", detail: "擷取視窗縮圖（必要）",
                    granted: permissions.screenRecording, action: Permissions.openScreenRecordingSettings
                )
                PermissionRow(
                    title: "輔助使用", detail: "顯示最小化視窗、精準切換到指定視窗（選用）",
                    granted: permissions.accessibility, action: Permissions.openAccessibilitySettings
                )
                Text("不授權也能當啟動台使用，只是少了視窗預覽與切換。")
                    .font(.caption).foregroundStyle(.secondary)
                // macOS 對同一個 App 通常只跳一次授權提示；之後（含 tccutil reset、ad-hoc 版更新後）
                // 申請會被直接拒絕且不會把 App 寫進清單，使用者只能用 ＋ 手動加入
                Text("按「授權…」後若系統設定的清單裡沒有 Liftoff，請按清單下方的 ＋，到「應用程式」選 Liftoff 加入。")
                    .font(.caption).foregroundStyle(.secondary)
                Text("更新後若系統設定裡的開關看起來是開的卻沒作用，請把 Liftoff 從清單移除（－）後重新加入。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            permissions.refresh()
            permissions.startPolling()
        }
        .onDisappear { permissions.stopPolling() }
    }
}

private struct PermissionRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let granted: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(granted ? .green : .orange)
            VStack(alignment: .leading) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if !granted { Button("授權…", action: action) }
        }
    }
}

// MARK: - 佈局

private struct LayoutSettings: View {
    let context: SettingsContext
    @Bindable var settings: AppSettings
    @State private var backups: [LayoutStore.Backup] = []
    @State private var pendingAction: PendingAction?
    @State private var message: String?
    /// 智慧整理的預覽（有值時顯示預覽面板）
    @State private var organizePlan: OrganizePlan?

    private enum PendingAction: Identifiable {
        case importLegacy, alphabetical, restore(LayoutStore.Backup)
        var id: String {
            switch self {
            case .importLegacy: "import"
            case .alphabetical: "alphabetical"
            case .restore(let backup): backup.url.path
            }
        }
    }

    var body: some View {
        Form {
            Section("整理") {
                Button("匯入舊版啟動台的排列…") { pendingAction = .importLegacy }
                    .disabled(LaunchpadImporter.databaseURL == nil)
                Button("智慧整理…") {
                    organizePlan = OrganizePlan(entries: context.catalog.entries, hidden: settings.hiddenApps, classifier: .bundled())
                }
                Button("依名稱重新排列…") { pendingAction = .alphabetical }
                Button("填滿各頁空位") {
                    run(.compact, success: String(localized: "已整理頁面"))
                }
                if let message { Text(message).font(.callout).foregroundStyle(.secondary) }
            }
            Section("備份") {
                Button("立即備份目前排列") {
                    run(.backup, success: nil)
                }
                ForEach(backups) { backup in
                    HStack {
                        Text(backup.name)
                        Spacer()
                        Button("還原") { pendingAction = .restore(backup) }
                        Button(role: .destructive) {
                            context.deleteBackup(backup)
                            reloadBackups()
                        } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                    }
                }
            }
            Section("隱藏的 App") {
                if settings.hiddenApps.isEmpty {
                    Text("沒有隱藏的 App（在啟動台的 App 上按右鍵可隱藏）").foregroundStyle(.secondary)
                }
                ForEach(settings.hiddenApps.sorted(), id: \.self) { id in
                    HStack {
                        if let image = context.icon(for: id) {
                            Image(nsImage: image).resizable().frame(width: 20, height: 20)
                        }
                        Text(context.name(for: id))
                        Spacer()
                        Button("恢復顯示") { settings.hiddenApps.remove(id) }
                    }
                }
            }
            Section("額外掃描的資料夾") {
                ForEach(settings.extraDirectories, id: \.self) { path in
                    HStack {
                        Text(path).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Button(role: .destructive) {
                            settings.extraDirectories.removeAll { $0 == path }
                        } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.borderless)
                    }
                }
                Button("加入資料夾…（例如外接硬碟上的 App）") { addDirectory() }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: reloadBackups)
        .sheet(isPresented: Binding(get: { organizePlan != nil }, set: { if !$0 { organizePlan = nil } })) {
            if let plan = organizePlan {
                OrganizePreview(plan: plan, context: context) { applyOrganize() } onCancel: { organizePlan = nil }
            }
        }
        .alert(item: $pendingAction) { action in
            Alert(
                title: Text(title(for: action)),
                message: Text("目前的排列會先自動備份，之後可在這裡還原。"),
                primaryButton: .default(Text("繼續")) { perform(action) },
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }

    private func title(for action: PendingAction) -> String {
        switch action {
        case .importLegacy: String(localized: "要改用舊版啟動台的排列嗎？")
        case .alphabetical: String(localized: "要依名稱重新排列所有 App 嗎？")
        case .restore(let backup): String(localized: "要還原「\(backup.name)」的排列嗎？")
        }
    }

    /// 版面指令都由主程式執行（它持有版面並負責存檔，且會先自動備份），這裡只送出請求並顯示結果。
    private func perform(_ action: PendingAction) {
        switch action {
        case .importLegacy: run(.importLegacy, success: String(localized: "已匯入舊版啟動台的排列"))
        case .alphabetical: run(.alphabetical, success: String(localized: "已依名稱重新排列"))
        case .restore(let backup): run(.restore, argument: backup.url.path, success: String(localized: "已還原"))
        }
    }

    /// 套用智慧整理：主程式以同一份 App 清單與分類表重算，結果與預覽相同（先自動備份目前排列）。
    private func applyOrganize() {
        organizePlan = nil
        run(.organize, success: String(localized: "已智慧整理，原本的排列已備份"))
    }

    /// 請主程式執行版面指令，完成後顯示結果並重新列出備份。
    /// - Parameters:
    ///   - command: 版面指令
    ///   - argument: 指令參數（還原時為備份檔路徑）
    ///   - success: 成功時顯示的訊息；nil 表示不顯示
    private func run(_ command: SettingsIPC.Command, argument: String? = nil, success: String?) {
        Task {
            if let error = await context.perform(command, argument: argument) {
                message = error
            } else if let success {
                message = success
            }
            reloadBackups()
        }
    }

    private func reloadBackups() {
        backups = context.backups()
    }

    private func addDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, !settings.extraDirectories.contains(url.path) {
            settings.extraDirectories.append(url.path)
        }
    }
}

#Preview("設定") {
    SettingsView(context: SettingsContext(settings: .shared, hostPID: nil))
}

#Preview("觸發方式") {
    TriggerSettings(context: SettingsContext(settings: .shared, hostPID: nil), settings: AppSettings.shared)
        .frame(width: 560, height: 520)
}

#Preview("外觀") {
    AppearanceSettings(settings: AppSettings.shared)
        .frame(width: 560, height: 720)
}

#Preview("佈局") {
    LayoutSettings(context: SettingsContext(settings: .shared, hostPID: nil), settings: AppSettings.shared)
        .frame(width: 560, height: 620)
}

// MARK: - 智慧整理預覽

/// 智慧整理的預覽：列出每個資料夾會收哪些 App、哪些留在外面，確認後才套用。
struct OrganizePreview: View {
    let plan: OrganizePlan
    let context: SettingsContext
    let onApply: () -> Void
    let onCancel: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 8, alignment: .top)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("智慧整理").font(.title2.bold())
                Text("將建立的資料夾：\(plan.groups.count)　留在資料夾外的 App：\(plan.loose.count)")
                    .foregroundStyle(.secondary)
                Text("目前的排列會先自動備份。").foregroundStyle(.secondary)
                if !plan.guessed.isEmpty {
                    Text("標示 ? 的 App 是依 App 自填的類別推測。").font(.caption).foregroundStyle(.secondary)
                }
                if plan.unclassifiedCount > 0 {
                    Text("判斷不出分類的 App：\(plan.unclassifiedCount)").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(20)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(plan.groups) { group in
                        section(title: String(localized: "\(group.folder.displayName)（\(group.apps.count)）"), apps: group.apps)
                    }
                    if !plan.loose.isEmpty {
                        section(title: String(localized: "留在資料夾外（\(plan.loose.count)）"), apps: plan.loose)
                    }
                }
                .padding(20)
            }
            Divider()
            HStack {
                Spacer()
                Button("取消", role: .cancel, action: onCancel).keyboardShortcut(.cancelAction)
                Button("套用", action: onApply).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 640, height: 600)
    }

    private func section(title: String, apps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(apps, id: \.self) { id in
                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            if let image = context.icon(for: id) {
                                Image(nsImage: image).resizable().frame(width: 40, height: 40)
                            } else {
                                Color.clear.frame(width: 40, height: 40)
                            }
                            if plan.guessed.contains(id) {
                                Image(systemName: "questionmark.circle.fill")
                                    .foregroundStyle(.white, .orange)
                                    .offset(x: 4, y: -4)
                            }
                        }
                        Text(context.name(for: id))
                            .font(.caption).lineLimit(2).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

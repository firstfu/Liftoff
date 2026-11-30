//
//  CustomIconKeeper.swift
//  Liftoff
//
//  更新後保留使用者自訂的 App 圖示（issue #19）。
//
//  在 Finder「取得資訊」貼上的圖示存在 App 套件裡（根目錄的 `Icon\r` 檔＋FinderInfo），
//  更新（Sparkle、brew、手動換 zip）整個換掉 Liftoff.app 時會一起消失。
//  做法：每次啟動，有自訂圖示就存一份到 Application Support 並記下當時的 build；
//  沒有自訂圖示但有存檔時，build 不同＝被更新蓋掉 → 貼回去；build 相同＝使用者自己移除 → 刪掉存檔。
//  與更新方式無關，brew／手動安裝也適用。Sparkle 安裝前另外再存一次，涵蓋「啟動後才換圖示、接著就更新」。
//
//  簽章：貼上圖示後 `codesign --strict` 會報 FinderInfo，但一般驗證與 designated requirement 仍成立，
//  TCC 權限不受影響（2026-12-01 實測，見 docs/context/reference/modules/updates.md）。
//

import AppKit

nonisolated enum CustomIconKeeper {
    enum Action: Equatable { case save, restore, forget, none }

    /// 決定這次啟動要做什麼。
    /// 只處理存檔時的同一個路徑：Debug 版、build 資料夾的副本與 /Applications 共用偏好，
    /// 版本號又相同，不比路徑的話會被誤判成「使用者移除了圖示」而刪掉存檔。
    /// - Parameters:
    ///   - hasCustomIcon: App 套件目前有沒有自訂圖示
    ///   - saved: 存檔時的 (build, 路徑)；沒有存檔為 nil
    ///   - current: 現在執行中的 (build, 路徑)
    static func action(hasCustomIcon: Bool, saved: (build: String, path: String)?, current: (build: String, path: String)) -> Action {
        if hasCustomIcon { return .save }
        guard let saved, saved.path == current.path else { return .none }
        return saved.build == current.build ? .forget : .restore
    }

    static let buildKey = "customIconSavedBuild"
    static let pathKey = "customIconSavedPath"
    static var storeURL: URL { Paths.support.appending(path: "custom-icon.png") }

    static func hasCustomIcon(at bundle: URL) -> Bool {
        FileManager.default.fileExists(atPath: bundle.appending(path: "Icon\r").path)
    }

    /// 啟動時呼叫（主程式，不在設定 process）。
    @MainActor
    static func run(bundle: URL = Bundle.main.bundleURL, defaults: UserDefaults = .standard) {
        let currentBuild = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let saved = defaults.string(forKey: buildKey).flatMap { build in defaults.string(forKey: pathKey).map { (build, $0) } }
        switch action(hasCustomIcon: hasCustomIcon(at: bundle), saved: saved, current: (currentBuild, bundle.path)) {
        case .save:
            save("啟動", bundle: bundle, build: currentBuild, defaults: defaults)
        case .restore:
            guard let image = NSImage(contentsOf: storeURL) else {
                forget(defaults)
                return
            }
            let ok = NSWorkspace.shared.setIcon(image, forFile: bundle.path, options: [])
            Log.app.notice("自訂圖示：更新後貼回 \(ok ? "成功" : "失敗", privacy: .public)（\(saved?.0 ?? "", privacy: .public) → \(currentBuild, privacy: .public)）")
            if ok {
                defaults.set(currentBuild, forKey: buildKey)
                NSApp.applicationIconImage = image
            }
        case .forget:
            forget(defaults)
        case .none:
            break
        }
    }

    /// 畫成單張 1024px PNG（tiffRepresentation 含全部尺寸，實測 37MB；setIcon 會自己產生各尺寸）
    private static func png1024(_ image: NSImage) -> Data? {
        let side = 1024
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: side, height: side)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }

    private static func forget(_ defaults: UserDefaults) {
        try? FileManager.default.removeItem(at: storeURL)
        defaults.removeObject(forKey: buildKey)
        defaults.removeObject(forKey: pathKey)
    }

    /// 有自訂圖示就存一份（Sparkle 安裝前也呼叫）。
    @MainActor
    static func save(_ reason: String, bundle: URL = Bundle.main.bundleURL, build: String? = nil, defaults: UserDefaults = .standard) {
        guard hasCustomIcon(at: bundle) else { return }
        let build = build ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
        guard let data = png1024(NSWorkspace.shared.icon(forFile: bundle.path)) else { return }
        do {
            try Paths.writeAtomically(data, to: storeURL)
            defaults.set(build, forKey: buildKey)
            defaults.set(bundle.path, forKey: pathKey)
            Log.app.notice("自訂圖示：已存一份（\(reason, privacy: .public)，build \(build, privacy: .public)）")
        } catch {
            Log.app.error("自訂圖示：存檔失敗 \(error.localizedDescription, privacy: .public)")
        }
    }
}

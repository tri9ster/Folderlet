import AppKit
import SwiftUI

/// NSStatusItem管理、メニュー構築、アイコン切替
final class StatusBarController {
    private let statusItem: NSStatusItem
    private let folderManager = FolderManager.shared
    private let notificationManager = NotificationManager.shared
    private let settings = SettingsManager.shared

    /// サブメニューのdelegateを保持するための配列
    private var menuDelegates: [FolderMenuDelegate] = []

    /// 設定ウィンドウ
    private var settingsWindowController: NSWindowController?

    /// ステータスバーボタン上のドロップゾーン
    private var dropZone: StatusBarDropZone?

    init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            // テンプレート画像を使用（ダーク/ライトモード自動対応）
            if let image = NSImage(named: "StatusBarIcon") {
                image.isTemplate = true
                button.image = image
            } else {
                // フォールバック: SF Symbolを使用
                button.image = NSImage(systemSymbolName: "folder.fill", accessibilityDescription: "Folderlet")
            }
            button.toolTip = "Folderlet"
        }

        buildMenu()

        // read-only → read-write Bookmarkマイグレーション（初回のみ）
        folderManager.migrateBookmarksIfNeeded()
        // マイグレーション後にメニューを再構築（Bookmark更新の反映）
        buildMenu()

        setupDropZone()

        // 「ほか N 件」から設定画面の最大項目数へ移動する
        NotificationCenter.default.addObserver(
            forName: .openSettingsFocusMaxItems,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showSettings(focusMaxItems: true)
        }
    }

    // MARK: - Menu Construction

    func buildMenu() {
        let menu = NSMenu()
        menuDelegates.removeAll()

        let folderURLs = folderManager.restoreBookmarks()

        for url in folderURLs {
            let folderName = url.lastPathComponent

            let submenu = NSMenu()
            let delegate = FolderMenuDelegate(folderURL: url, isRootFolder: true)
            delegate.onRemoveFolder = { [weak self] url in
                self?.removeRegisteredFolder(url: url)
            }
            submenu.delegate = delegate
            menuDelegates.append(delegate)

            let item = NSMenuItem(title: folderName, action: nil, keyEquivalent: "")
            item.submenu = submenu
            if settings.showIcons {
                item.setFileIcon(forPath: url.path)
            }
            menu.addItem(item)
        }

        if !folderURLs.isEmpty {
            menu.addItem(.separator())
        }

        // フォルダ追加
        let addItem = NSMenuItem(title: String.loc("menu.addFolder"), action: #selector(addFolder), keyEquivalent: "")
        addItem.target = self
        addItem.image = NSImage(systemSymbolName: "folder.badge.plus", accessibilityDescription: nil)
        addItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(addItem)

        menu.addItem(.separator())

        // 設定
        let settingsItem = NSMenuItem(title: String.loc("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        // About
        let aboutItem = NSMenuItem(title: String.loc("menu.about"), action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        aboutItem.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: nil)
        aboutItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        // 終了
        let quitItem = NSMenuItem(title: String.loc("menu.quit"), action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        quitItem.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        quitItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Drop Zone

    private func setupDropZone() {
        guard let button = statusItem.button else { return }

        let zone = StatusBarDropZone(frame: button.bounds)
        zone.autoresizingMask = [.width, .height]
        zone.onDropFolderURL = { [weak self] url in
            self?.handleDroppedFolder(url: url)
        }
        button.addSubview(zone)
        dropZone = zone
    }

    private func handleDroppedFolder(url: URL) {
        let result = folderManager.addFolder(url: url)
        switch result {
        case .added(let url):
            buildMenu()
            notificationManager.send(
                title: String.loc("notification.added.title"),
                body: String.loc("notification.added.body \(url.path)")
            )
        case .duplicate(let url):
            let alert = NSAlert()
            alert.messageText = String.loc("alert.duplicate.title")
            alert.informativeText = String.loc("alert.duplicate.message \(url.lastPathComponent)")
            alert.alertStyle = .informational
            alert.addButton(withTitle: "OK")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        case .failed:
            notificationManager.send(
                title: String.loc("notification.failed.title"),
                body: String.loc("notification.failed.body \(url.lastPathComponent)")
            )
        case .cancelled:
            break
        }
    }

    // MARK: - Folder Removal

    private func removeRegisteredFolder(url: URL) {
        let alert = NSAlert()
        alert.messageText = String.loc("alert.removeFolder.title")
        alert.informativeText = String.loc("alert.removeFolder.message \(url.lastPathComponent)")
        alert.alertStyle = .warning
        alert.addButton(withTitle: String.loc("alert.removeFolder.yes"))
        alert.addButton(withTitle: String.loc("alert.removeFolder.no"))

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        folderManager.removeFolder(at: url)
        buildMenu()
    }

    // MARK: - Icon Switching

    func setLoadingIcon() {
        if let button = statusItem.button {
            if let image = NSImage(named: "StatusBarIconLoading") {
                image.isTemplate = true
                button.image = image
            }
        }
    }

    func setNormalIcon() {
        if let button = statusItem.button {
            if let image = NSImage(named: "StatusBarIcon") {
                image.isTemplate = true
                button.image = image
            } else {
                button.image = NSImage(systemSymbolName: "folder.fill", accessibilityDescription: "Folderlet")
            }
        }
    }

    // MARK: - Actions

    @objc private func addFolder() {
        setLoadingIcon()
        defer { setNormalIcon() }

        let result = folderManager.addFolderViaOpenPanel()
        switch result {
        case .added(let url):
            buildMenu()
            notificationManager.send(
                title: String.loc("notification.added.title"),
                body: String.loc("notification.added.body \(url.path)")
            )
        case .duplicate(let url):
            let alert = NSAlert()
            alert.messageText = String.loc("alert.duplicate.title")
            alert.informativeText = String.loc("alert.duplicate.message \(url.lastPathComponent)")
            alert.alertStyle = .informational
            alert.addButton(withTitle: "OK")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        case .cancelled:
            break
        case .failed:
            break
        }
    }

    @objc private func openSettings() {
        showSettings(focusMaxItems: false)
    }

    /// 設定画面を開く。focusMaxItems が true なら一般タブの最大項目数の入力欄にフォーカスする
    private func showSettings(focusMaxItems: Bool) {
        if let existingController = settingsWindowController {
            existingController.window?.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            if focusMaxItems {
                NotificationCenter.default.post(name: .settingsFocusMaxItems, object: nil)
            }
            return
        }

        let settingsView = SettingsView(focusMaxItemsOnAppear: focusMaxItems, onMenuRebuildNeeded: { [weak self] in
            self?.buildMenu()
            self?.settingsWindowController?.window?.title = String.loc("window.settings.title")
        })
        let hostingController = NSHostingController(rootView: settingsView)

        let window = NSWindow(contentViewController: hostingController)
        window.title = String.loc("window.settings.title")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 480, height: 400))
        window.center()

        let controller = NSWindowController(window: window)
        settingsWindowController = controller

        // Dockアイコンを一時的に表示し、最前面に出す
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
        window.orderFrontRegardless()

        // ウィンドウが閉じたらDockアイコンを非表示に戻す
        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            self?.settingsWindowController = nil
            NSApp.setActivationPolicy(.accessory)
        }
    }

    @objc private func showAbout() {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"

        let alert = NSAlert()
        alert.messageText = "Folderlet"
        alert.informativeText = String.loc("about.description \(version) \(build)")
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
        NSApp.setActivationPolicy(.accessory)
    }

    @objc private func quitApp() {
        folderManager.releaseAllAccess()
        NSApp.terminate(nil)
    }
}

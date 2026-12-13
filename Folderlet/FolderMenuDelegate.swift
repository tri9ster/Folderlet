import AppKit
import ImageIO
import QuickLookThumbnailing
import UniformTypeIdentifiers

/// 画像ファイルのアイコン用に、小さいサムネイルを作って覚えておく
/// メニューは開くたびに作り直すので、同じ画像を何度も読み込まないようにする
final class ImageIconLoader {
    static let shared = ImageIconLoader()

    private let cache = NSCache<NSString, NSImage>()
    private static let iconSize = CGSize(width: 16, height: 16)

    private init() {
        cache.countLimit = 2000
    }

    /// 画像ファイルなら、サムネイルを用意して completion に渡す（メインスレッドで呼ぶ）
    /// 画像でないとき・作れなかったときは何もしない
    func loadIcon(for url: URL, completion: @escaping (NSImage) -> Void) {
        guard let values = try? url.resourceValues(forKeys: [.contentTypeKey, .contentModificationDateKey]),
              let type = values.contentType, type.conforms(to: .image) else { return }

        // ファイルが変わったら作り直すよう、更新日時も鍵に含める
        let stamp = values.contentModificationDate?.timeIntervalSince1970 ?? 0
        let key = "\(url.path)|\(stamp)" as NSString
        if let cached = cache.object(forKey: key) {
            completion(cached)
            return
        }

        let scale = NSScreen.main?.backingScaleFactor ?? 2
        let maxPixel = max(Self.iconSize.width, Self.iconSize.height) * scale

        // まずアプリの中で ImageIO を使って縮小する（QuickLook の拡張機能に頼らない）
        queue.async { [weak self] in
            if let cgImage = Self.makeThumbnail(url: url, maxPixel: maxPixel) {
                DispatchQueue.main.async {
                    self?.deliver(cgImage, key: key, completion: completion)
                }
                return
            }
            // ImageIO で読めない形式は、プレビューと同じく QuickLook に任せる
            let request = QLThumbnailGenerator.Request(
                fileAt: url,
                size: Self.iconSize,
                scale: scale,
                representationTypes: .all
            )
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                guard let cgImage = representation?.cgImage else { return }
                DispatchQueue.main.async {
                    self?.deliver(cgImage, key: key, completion: completion)
                }
            }
        }
    }

    /// 裏でサムネイルを作るためのキュー
    private let queue = DispatchQueue(label: "ImageIconLoader", qos: .userInitiated, attributes: .concurrent)

    private func deliver(_ cgImage: CGImage, key: NSString, completion: (NSImage) -> Void) {
        let image = NSImage(cgImage: cgImage, size: Self.fittedSize(for: cgImage))
        cache.setObject(image, forKey: key)
        completion(image)
    }

    /// ImageIO で、長い辺が maxPixel の縮小画像を作る（写真の向きの情報も反映する）
    private static func makeThumbnail(url: URL, maxPixel: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel)
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// 縦横の比を保ったまま、16pt の枠に収まる大きさ
    private static func fittedSize(for cgImage: CGImage) -> NSSize {
        let w = CGFloat(cgImage.width), h = CGFloat(cgImage.height)
        guard w > 0, h > 0 else { return iconSize }
        let ratio = min(iconSize.width / w, iconSize.height / h)
        return NSSize(width: w * ratio, height: h * ratio)
    }
}

extension NSMenuItem {
    /// ファイル・フォルダのアイコンを、名前の先頭に必ず表示する
    /// （macOS 27 以降は既定で画像が隠されるため、表示を明示する）
    func setFileIcon(forPath path: String) {
        let icon = NSWorkspace.shared.icon(forFile: path)
        icon.size = NSSize(width: 16, height: 16)
        image = icon
        if #available(macOS 27.0, *) {
            preferredImageVisibility = .visible
        }
    }

    /// 画像ファイルなら、アイコンを画像のサムネイルに差し替える（できるまでは通常のアイコン）
    func setImageThumbnailIcon(for url: URL) {
        ImageIconLoader.shared.loadIcon(for: url) { [weak self] thumbnail in
            self?.image = thumbnail
        }
    }
}

/// NSMenuDelegate実装 — 遅延読み込みによる階層メニュー生成
/// Python版LazyMenuに相当
final class FolderMenuDelegate: NSObject, NSMenuDelegate {
    let folderURL: URL
    /// トップレベルの登録フォルダかどうか（登録削除ボタンの表示に使用）
    let isRootFolder: Bool
    /// フォルダ登録削除時のコールバック
    var onRemoveFolder: ((URL) -> Void)?
    private let settings = SettingsManager.shared
    /// ファイルプレビューサブメニューのdelegateを保持する配列
    private var filePreviewDelegates: [FilePreviewMenuDelegate] = []
    /// Folder Actionsサブメニューのdelegateを保持
    private var folderActionsDelegate: FolderActionsMenuDelegate?

    init(folderURL: URL, isRootFolder: Bool = false) {
        self.folderURL = folderURL
        self.isRootFolder = isRootFolder
        super.init()
    }

    // MARK: - Actions

    @objc func openItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    /// 「ほか N 件」から、設定画面の最大項目数へ移動する
    @objc func openMaxItemsSettings(_ sender: NSMenuItem) {
        NotificationCenter.default.post(name: .openSettingsFocusMaxItems, object: nil)
    }

    // MARK: - Terminal

    static let terminalBundleID = "com.apple.Terminal"

    static var terminalAppURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: terminalBundleID)
    }

    @objc func openInNewTerminalWindow(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        openTerminalWindow(at: url)
    }

    @objc func openInNewTerminalTab(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        // Terminal.app のシステムサービス「New Terminal Tab at Folder」を呼ぶ
        let pasteboard = NSPasteboard(name: NSPasteboard.Name((Bundle.main.bundleIdentifier ?? "Folderlet") + ".terminalService"))
        pasteboard.clearContents()
        pasteboard.writeObjects([url as NSURL])
        pasteboard.setString(url.path, forType: .string)
        if !NSPerformService("New Terminal Tab at Folder", pasteboard) {
            // サービスが無効・見つからない場合は新規ウインドウで開く
            openTerminalWindow(at: url)
        }
    }

    private func openTerminalWindow(at folderURL: URL) {
        guard let terminalURL = Self.terminalAppURL else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.open([folderURL], withApplicationAt: terminalURL, configuration: configuration)
    }

    @objc func copyItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([url as NSURL])
    }

    @objc func copyPath(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(url.path, forType: .string)
    }

    @objc func removeFolderRegistration(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        onRemoveFolder?(url)
    }

    @objc func pasteHere(_ sender: NSMenuItem) {
        guard let destinationFolder = sender.representedObject as? URL else { return }
        let fileURLs = Self.fileURLsFromPasteboard()
        guard !fileURLs.isEmpty else { return }

        let names = fileURLs.map { $0.lastPathComponent }.joined(separator: "\n")
        let alert = NSAlert()
        alert.messageText = String.loc("alert.paste.title")
        alert.informativeText = String.loc("alert.paste.message \(names) \(destinationFolder.lastPathComponent)")
        alert.alertStyle = .informational
        alert.addButton(withTitle: String.loc("alert.paste.yes"))
        alert.addButton(withTitle: String.loc("alert.paste.no"))

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        performFileOperation(fileURLs: fileURLs, destinationFolder: destinationFolder) { fm, sourceURL, destURL in
            try fm.copyItem(at: sourceURL, to: destURL)
        } errorMessageKey: { sourceName, errorDescription in
            String.loc("alert.paste.error \(sourceName) \(errorDescription)")
        }
    }

    @objc func moveHere(_ sender: NSMenuItem) {
        guard let destinationFolder = sender.representedObject as? URL else { return }
        let fileURLs = Self.fileURLsFromPasteboard()
        guard !fileURLs.isEmpty else { return }

        let names = fileURLs.map { $0.lastPathComponent }.joined(separator: "\n")
        let alert = NSAlert()
        alert.messageText = String.loc("alert.move.title")
        alert.informativeText = String.loc("alert.move.message \(names) \(destinationFolder.lastPathComponent)")
        alert.alertStyle = .warning
        alert.addButton(withTitle: String.loc("alert.move.yes"))
        alert.addButton(withTitle: String.loc("alert.move.no"))

        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        guard response == .alertFirstButtonReturn else { return }

        performFileOperation(fileURLs: fileURLs, destinationFolder: destinationFolder) { fm, sourceURL, destURL in
            try fm.moveItem(at: sourceURL, to: destURL)
        } errorMessageKey: { sourceName, errorDescription in
            String.loc("alert.move.error \(sourceName) \(errorDescription)")
        }
    }

    // MARK: - Paste/Move Helpers

    /// ファイル操作を実行する
    private func performFileOperation(
        fileURLs: [URL],
        destinationFolder: URL,
        operation: (FileManager, URL, URL) throws -> Void,
        errorMessageKey: (String, String) -> String
    ) {
        let fm = FileManager.default

        for sourceURL in fileURLs {
            let destURL = resolveDestinationURL(source: sourceURL, destinationFolder: destinationFolder, fileManager: fm)
            do {
                try operation(fm, sourceURL, destURL)
            } catch {
                showErrorAlert(message: errorMessageKey(sourceURL.lastPathComponent, error.localizedDescription))
            }
        }
    }

    /// クリップボードからファイルURLを取得する
    static func fileURLsFromPasteboard() -> [URL] {
        guard let items = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL] else {
            return []
        }
        // サンドボックス環境ではfileExistsがfalseを返す場合があるため、
        // URLがファイルスキームであればそのまま返す
        return items.filter { $0.isFileURL }
    }

    /// 同名ファイルが存在する場合、上書き確認 → いいえなら連番サフィックス付きURLを返す
    private func resolveDestinationURL(source: URL, destinationFolder: URL, fileManager fm: FileManager) -> URL {
        let fileName = source.lastPathComponent
        let destURL = destinationFolder.appendingPathComponent(fileName)

        guard fm.fileExists(atPath: destURL.path) else { return destURL }

        // 上書き確認
        let overwriteAlert = NSAlert()
        overwriteAlert.messageText = String.loc("alert.overwrite.title")
        overwriteAlert.informativeText = String.loc("alert.overwrite.message \(fileName)")
        overwriteAlert.alertStyle = .warning
        overwriteAlert.addButton(withTitle: String.loc("alert.overwrite.yes"))
        overwriteAlert.addButton(withTitle: String.loc("alert.overwrite.no"))

        NSApp.activate(ignoringOtherApps: true)
        let overwriteResponse = overwriteAlert.runModal()

        if overwriteResponse == .alertFirstButtonReturn {
            // 上書き: 既存ファイルを削除してから同じパスを返す
            try? fm.removeItem(at: destURL)
            return destURL
        }

        // 連番サフィックスを付与
        return uniqueURL(for: destURL, fileManager: fm)
    }

    /// ファイル名に連番サフィックスを付与してユニークなURLを返す
    private func uniqueURL(for url: URL, fileManager fm: FileManager) -> URL {
        let directory = url.deletingLastPathComponent()
        let baseName = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var counter = 2

        while true {
            let newName = ext.isEmpty ? "\(baseName) \(counter)" : "\(baseName) \(counter).\(ext)"
            let newURL = directory.appendingPathComponent(newName)
            if !fm.fileExists(atPath: newURL.path) {
                return newURL
            }
            counter += 1
        }
    }

    private func showErrorAlert(message: String) {
        let alert = NSAlert()
        alert.messageText = String.loc("alert.fileOperation.errorTitle")
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    // MARK: - NSMenuDelegate

    /// 開くたびにフォルダを読み直し、Finder などでの変更をすぐ反映する
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        buildMenuItems(in: menu)
    }

    /// メニューがキーイベント検索で全サブメニューを走査するのを防止
    /// これがないとtype-to-select時にすべてのサブメニューの menuNeedsUpdate が呼ばれ、
    /// 大量のファイルI/Oが発生してフリーズする
    func menu(_ menu: NSMenu, keyEquivalent event: NSEvent, at index: Int) -> Bool {
        return false
    }

    func menuHasKeyEquivalent(_ menu: NSMenu, for event: NSEvent, target: AutoreleasingUnsafeMutablePointer<AnyObject?>, action: UnsafeMutablePointer<Selector?>) -> Bool {
        return false
    }

    // MARK: - Menu Construction

    private func buildMenuItems(in menu: NSMenu) {
        filePreviewDelegates.removeAll()

        let maxItems = settings.maxItems
        let excludeSet = Set(settings.excludeFolders)
        let showFiles = settings.showFiles
        let showHidden = settings.showHidden
        let showIcons = settings.showIcons
        let showFileSize = settings.showFileSize
        let showModDate = settings.showModDate
        let sortOrder = settings.sortOrder
        let browsePackageContents = settings.browsePackageContents
        let showFolderActions = settings.showFolderActions
        let folderActionsPosition = settings.folderActionsPosition

        // Folder Actions（上部配置の場合）
        if showFolderActions && folderActionsPosition == .top {
            addFolderActionsItem(to: menu)
            menu.addItem(.separator())
        }

        // フォルダ内容を列挙
        let fileManager = FileManager.default
        do {
            var resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isPackageKey, .isHiddenKey, .isSymbolicLinkKey, .localizedNameKey]
            if showFileSize { resourceKeys.insert(.fileSizeKey) }
            if showModDate { resourceKeys.insert(.contentModificationDateKey) }
            // ソートにもメタデータが必要
            if sortOrder == .sizeLargest || sortOrder == .sizeSmallest { resourceKeys.insert(.fileSizeKey) }
            if sortOrder == .dateNewest || sortOrder == .dateOldest { resourceKeys.insert(.contentModificationDateKey) }

            let contents = try fileManager.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: Array(resourceKeys),
                options: showHidden ? [] : [.skipsHiddenFiles]
            )

            var folders: [(name: String, url: URL)] = []
            var files: [(name: String, url: URL, size: Int?, modDate: Date?)] = []

            for itemURL in contents {
                let resourceValues = try itemURL.resourceValues(forKeys: resourceKeys)
                let name = resourceValues.localizedName ?? itemURL.lastPathComponent

                if !showHidden, resourceValues.isHidden == true { continue }
                if excludeSet.contains(itemURL.lastPathComponent) { continue }
                if resourceValues.isSymbolicLink == true { continue }

                let isDir = resourceValues.isDirectory == true
                let isPackage = resourceValues.isPackage == true

                if isDir && !(isPackage && !browsePackageContents) {
                    folders.append((name: name, url: itemURL))
                } else if showFiles {
                    files.append((
                        name: name,
                        url: itemURL,
                        size: resourceValues.fileSize,
                        modDate: resourceValues.contentModificationDate
                    ))
                }
            }

            // ソート
            folders.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            sortFiles(&files, by: sortOrder)

            // フォルダ項目を追加
            for (index, folder) in folders.enumerated() {
                if index >= maxItems {
                    let overflow = NSMenuItem(title: String.loc("menu.morefolders \(folders.count - index)"), action: #selector(openMaxItemsSettings(_:)), keyEquivalent: "")
                    overflow.target = self
                    menu.addItem(overflow)
                    break
                }

                let submenu = NSMenu()
                let delegate = FolderMenuDelegate(folderURL: folder.url)
                submenu.delegate = delegate

                let item = NSMenuItem(title: folder.name, action: nil, keyEquivalent: "")
                item.submenu = submenu
                item.representedObject = delegate
                if showIcons {
                    item.setFileIcon(forPath: folder.url.path)
                }
                menu.addItem(item)
            }

            // ファイル項目を追加
            if showFiles && !files.isEmpty {
                if !folders.isEmpty {
                    menu.addItem(.separator())
                }

                for (index, file) in files.enumerated() {
                    if index >= maxItems {
                        let overflow = NSMenuItem(title: String.loc("menu.morefiles \(files.count - index)"), action: #selector(openMaxItemsSettings(_:)), keyEquivalent: "")
                        overflow.target = self
                        menu.addItem(overflow)
                        break
                    }

                    let meta = metadataString(size: file.size, modDate: file.modDate, showSize: showFileSize, showDate: showModDate)
                    let title = meta != nil ? "\(file.name)  \(meta!)" : file.name

                    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                    if showIcons {
                        item.setFileIcon(forPath: file.url.path)
                        item.setImageThumbnailIcon(for: file.url)
                    }

                    // ファイルプレビューサブメニュー
                    let previewSubmenu = NSMenu()
                    let previewDelegate = FilePreviewMenuDelegate(fileURL: file.url)
                    previewSubmenu.delegate = previewDelegate
                    filePreviewDelegates.append(previewDelegate)
                    item.submenu = previewSubmenu

                    menu.addItem(item)
                }
            }

            // 空フォルダ表示
            if folders.isEmpty && files.isEmpty {
                let emptyItem = NSMenuItem(title: String.loc("menu.emptyFolder"), action: nil, keyEquivalent: "")
                emptyItem.isEnabled = false
                menu.addItem(emptyItem)
            }

            // Folder Actions（下部配置の場合）
            if showFolderActions && folderActionsPosition == .bottom {
                menu.addItem(.separator())
                addFolderActionsItem(to: menu)
            }

        } catch let error as NSError where error.code == NSFileReadNoPermissionError {
            let item = NSMenuItem(title: "🔒 \(String.loc("menu.accessDenied"))", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } catch {
            let item = NSMenuItem(title: "❌ \(String.loc("menu.error"))", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
    }

    // MARK: - Folder Actions Submenu

    private func addFolderActionsItem(to menu: NSMenu) {
        let actionsItem = NSMenuItem(title: String.loc("menu.folderActions"), action: nil, keyEquivalent: "")
        actionsItem.image = NSWorkspace.shared.icon(forFile: folderURL.path)
        actionsItem.image?.size = NSSize(width: 16, height: 16)

        let actionsSubmenu = NSMenu()
        let delegate = FolderActionsMenuDelegate(
            folderURL: folderURL,
            isRootFolder: isRootFolder,
            actionTarget: self
        )
        actionsSubmenu.delegate = delegate
        folderActionsDelegate = delegate

        actionsItem.submenu = actionsSubmenu
        menu.addItem(actionsItem)
    }

    // MARK: - Sorting

    private func sortFiles(
        _ files: inout [(name: String, url: URL, size: Int?, modDate: Date?)],
        by order: SettingsManager.SortOrder
    ) {
        switch order {
        case .name:
            files.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .dateNewest:
            files.sort { ($0.modDate ?? .distantPast) > ($1.modDate ?? .distantPast) }
        case .dateOldest:
            files.sort { ($0.modDate ?? .distantPast) < ($1.modDate ?? .distantPast) }
        case .sizeLargest:
            files.sort { ($0.size ?? 0) > ($1.size ?? 0) }
        case .sizeSmallest:
            files.sort { ($0.size ?? 0) < ($1.size ?? 0) }
        }
    }

    // MARK: - Metadata Formatting

    private static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "M/d HH:mm"
        return f
    }()

    private static let fullDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy/M/d"
        return f
    }()

    private func metadataString(size: Int?, modDate: Date?, showSize: Bool, showDate: Bool) -> String? {
        var parts: [String] = []

        if showSize, let size {
            parts.append(Self.byteFormatter.string(fromByteCount: Int64(size)))
        }

        if showDate, let modDate {
            let calendar = Calendar.current
            if calendar.isDateInToday(modDate) {
                parts.append(Self.timeFormatter.string(from: modDate))
            } else if calendar.component(.year, from: modDate) == calendar.component(.year, from: Date()) {
                parts.append(Self.dateTimeFormatter.string(from: modDate))
            } else {
                parts.append(Self.fullDateFormatter.string(from: modDate))
            }
        }

        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }
}

// MARK: - Folder Actions Menu Delegate

/// Folder Actionsサブメニュー専用のNSMenuDelegate
/// サブメニューが開かれるたびに再構築し、クリップボード状態を常に最新に反映する
final class FolderActionsMenuDelegate: NSObject, NSMenuDelegate {
    private let folderURL: URL
    private let isRootFolder: Bool
    /// アクションのtarget（FolderMenuDelegate）への参照
    private weak var actionTarget: FolderMenuDelegate?

    init(folderURL: URL, isRootFolder: Bool, actionTarget: FolderMenuDelegate) {
        self.folderURL = folderURL
        self.isRootFolder = isRootFolder
        self.actionTarget = actionTarget
        super.init()
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        // 毎回再構築してクリップボード状態を最新にする
        menu.removeAllItems()
        buildActions(in: menu)
    }

    /// キーイベント検索によるサブメニュー走査を防止
    func menuHasKeyEquivalent(_ menu: NSMenu, for event: NSEvent, target: AutoreleasingUnsafeMutablePointer<AnyObject?>, action: UnsafeMutablePointer<Selector?>) -> Bool {
        return false
    }

    // MARK: - Menu Construction

    private func buildActions(in menu: NSMenu) {
        guard let target = actionTarget else { return }

        // このフォルダを開く
        let openMenuItem = NSMenuItem(
            title: String.loc("menu.openFolder"),
            action: #selector(FolderMenuDelegate.openItem(_:)),
            keyEquivalent: ""
        )
        openMenuItem.target = target
        openMenuItem.representedObject = folderURL
        openMenuItem.image = NSWorkspace.shared.icon(forFile: folderURL.path)
        openMenuItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(openMenuItem)

        // 新規ターミナル / 新規ターミナルタブでフォルダに移動
        let hasTerminal = FolderMenuDelegate.terminalAppURL != nil

        let terminalWindowItem = NSMenuItem(
            title: String.loc("context.openInNewTerminal"),
            action: hasTerminal ? #selector(FolderMenuDelegate.openInNewTerminalWindow(_:)) : nil,
            keyEquivalent: ""
        )
        terminalWindowItem.target = target
        terminalWindowItem.representedObject = folderURL
        terminalWindowItem.image = NSImage(systemSymbolName: "terminal", accessibilityDescription: nil)
        terminalWindowItem.image?.size = NSSize(width: 16, height: 16)
        if !hasTerminal { terminalWindowItem.isEnabled = false }
        menu.addItem(terminalWindowItem)

        let terminalTabItem = NSMenuItem(
            title: String.loc("context.openInNewTerminalTab"),
            action: hasTerminal ? #selector(FolderMenuDelegate.openInNewTerminalTab(_:)) : nil,
            keyEquivalent: ""
        )
        terminalTabItem.target = target
        terminalTabItem.representedObject = folderURL
        terminalTabItem.image = NSImage(systemSymbolName: "plus.rectangle.on.rectangle", accessibilityDescription: nil)
        terminalTabItem.image?.size = NSSize(width: 16, height: 16)
        if !hasTerminal { terminalTabItem.isEnabled = false }
        menu.addItem(terminalTabItem)

        menu.addItem(.separator())

        // コピー
        let copyMenuItem = NSMenuItem(
            title: String.loc("context.copy"),
            action: #selector(FolderMenuDelegate.copyItem(_:)),
            keyEquivalent: ""
        )
        copyMenuItem.target = target
        copyMenuItem.representedObject = folderURL
        copyMenuItem.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)
        copyMenuItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(copyMenuItem)

        // パスをコピー
        let copyPathTitle = String.loc("context.copyPathOf \(folderURL.lastPathComponent)")
        let copyPathMenuItem = NSMenuItem(
            title: copyPathTitle,
            action: #selector(FolderMenuDelegate.copyPath(_:)),
            keyEquivalent: ""
        )
        copyPathMenuItem.target = target
        copyPathMenuItem.representedObject = folderURL
        copyPathMenuItem.image = NSImage(systemSymbolName: "link", accessibilityDescription: nil)
        copyPathMenuItem.image?.size = NSSize(width: 16, height: 16)
        menu.addItem(copyPathMenuItem)

        // ここにペースト（コピー）/ ここに移動
        let hasClipboardFiles = !FolderMenuDelegate.fileURLsFromPasteboard().isEmpty

        menu.addItem(.separator())

        let pasteMenuItem = NSMenuItem(
            title: String.loc("context.pasteHere"),
            action: hasClipboardFiles ? #selector(FolderMenuDelegate.pasteHere(_:)) : nil,
            keyEquivalent: ""
        )
        pasteMenuItem.target = target
        pasteMenuItem.representedObject = folderURL
        pasteMenuItem.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
        pasteMenuItem.image?.size = NSSize(width: 16, height: 16)
        if !hasClipboardFiles { pasteMenuItem.isEnabled = false }
        menu.addItem(pasteMenuItem)

        let moveMenuItem = NSMenuItem(
            title: String.loc("context.moveHere"),
            action: hasClipboardFiles ? #selector(FolderMenuDelegate.moveHere(_:)) : nil,
            keyEquivalent: ""
        )
        moveMenuItem.target = target
        moveMenuItem.representedObject = folderURL
        moveMenuItem.image = NSImage(systemSymbolName: "arrow.right.doc.on.clipboard", accessibilityDescription: nil)
        moveMenuItem.image?.size = NSSize(width: 16, height: 16)
        if !hasClipboardFiles { moveMenuItem.isEnabled = false }
        menu.addItem(moveMenuItem)

        // 登録を削除（トップレベルの登録フォルダのみ）
        if isRootFolder {
            menu.addItem(.separator())

            let removeMenuItem = NSMenuItem(
                title: String.loc("context.removeFolder"),
                action: #selector(FolderMenuDelegate.removeFolderRegistration(_:)),
                keyEquivalent: ""
            )
            removeMenuItem.target = target
            removeMenuItem.representedObject = folderURL
            removeMenuItem.image = NSImage(systemSymbolName: "trash", accessibilityDescription: nil)
            removeMenuItem.image?.size = NSSize(width: 16, height: 16)
            menu.addItem(removeMenuItem)
        }
    }
}

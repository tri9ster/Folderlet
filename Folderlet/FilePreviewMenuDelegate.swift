import AppKit
import QuickLookThumbnailing

/// ファイルプレビューサブメニューのNSMenuDelegate実装
/// ファイル項目を展開すると、開くアクション・サムネイルプレビュー・プロパティを表示する
final class FilePreviewMenuDelegate: NSObject, NSMenuDelegate {
    let fileURL: URL
    private var isPopulated = false

    init(fileURL: URL) {
        self.fileURL = fileURL
        super.init()
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard !isPopulated else { return }
        isPopulated = true

        menu.removeAllItems()
        buildPreviewMenu(in: menu)
    }

    /// キーイベント検索によるサブメニュー走査を防止
    func menuHasKeyEquivalent(_ menu: NSMenu, for event: NSEvent, target: AutoreleasingUnsafeMutablePointer<AnyObject?>, action: UnsafeMutablePointer<Selector?>) -> Bool {
        return false
    }

    // MARK: - Menu Construction

    private func buildPreviewMenu(in menu: NSMenu) {
        // 「開く」
        let openItem = NSMenuItem(title: String.loc("preview.open"), action: #selector(openFile(_:)), keyEquivalent: "")
        openItem.target = self
        openItem.representedObject = fileURL
        openItem.image = NSImage(systemSymbolName: "arrow.up.forward.square", accessibilityDescription: nil)
        openItem.image?.size = NSSize(width: 14, height: 14)
        menu.addItem(openItem)

        // 「このアプリケーションで開く」サブメニュー
        let openWithItem = NSMenuItem(title: String.loc("preview.openWith"), action: nil, keyEquivalent: "")
        let openWithMenu = NSMenu()
        buildOpenWithMenu(openWithMenu)
        openWithItem.submenu = openWithMenu
        menu.addItem(openWithItem)

        menu.addItem(.separator())

        // サムネイルプレビュー（非同期で読み込み）
        let previewItem = NSMenuItem()
        let previewView = ThumbnailPreviewView(fileURL: fileURL)
        previewItem.view = previewView
        menu.addItem(previewItem)

        menu.addItem(.separator())

        // ファイルプロパティ
        buildPropertyItems(in: menu)
    }

    // MARK: - Open With Menu

    private func buildOpenWithMenu(_ menu: NSMenu) {
        let appURLs = NSWorkspace.shared.urlsForApplications(toOpen: fileURL)

        if appURLs.isEmpty {
            let noApp = NSMenuItem(title: String.loc("preview.noApps"), action: nil, keyEquivalent: "")
            noApp.isEnabled = false
            menu.addItem(noApp)
            return
        }

        // 最大15個に制限
        for appURL in appURLs.prefix(15) {
            let appName = FileManager.default.displayName(atPath: appURL.path)
            let item = NSMenuItem(title: appName, action: #selector(openWithApp(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = appURL

            let appIcon = NSWorkspace.shared.icon(forFile: appURL.path)
            appIcon.size = NSSize(width: 16, height: 16)
            item.image = appIcon
            menu.addItem(item)
        }
    }

    // MARK: - Property Items

    private func buildPropertyItems(in menu: NSMenu) {
        let resourceKeys: Set<URLResourceKey> = [
            .fileSizeKey, .totalFileSizeKey,
            .contentModificationDateKey, .creationDateKey,
            .contentTypeKey, .localizedNameKey
        ]

        guard let values = try? fileURL.resourceValues(forKeys: resourceKeys) else { return }

        // ファイル種類
        if let contentType = values.contentType {
            let typeItem = NSMenuItem(title: String.loc("preview.type \(contentType.localizedDescription ?? contentType.identifier)"), action: nil, keyEquivalent: "")
            typeItem.isEnabled = false
            menu.addItem(typeItem)
        }

        // ファイルサイズ
        if let size = values.totalFileSize ?? values.fileSize {
            let formatter = ByteCountFormatter()
            formatter.countStyle = .file
            let sizeItem = NSMenuItem(title: String.loc("preview.size \(formatter.string(fromByteCount: Int64(size)))"), action: nil, keyEquivalent: "")
            sizeItem.isEnabled = false
            menu.addItem(sizeItem)
        }

        // 作成日
        if let creationDate = values.creationDate {
            let dateItem = NSMenuItem(title: String.loc("preview.created \(Self.dateFormatter.string(from: creationDate))"), action: nil, keyEquivalent: "")
            dateItem.isEnabled = false
            menu.addItem(dateItem)
        }

        // 更新日
        if let modDate = values.contentModificationDate {
            let dateItem = NSMenuItem(title: String.loc("preview.modified \(Self.dateFormatter.string(from: modDate))"), action: nil, keyEquivalent: "")
            dateItem.isEnabled = false
            menu.addItem(dateItem)
        }

        menu.addItem(.separator())

        // Finderで表示
        let revealItem = NSMenuItem(title: String.loc("preview.revealInFinder"), action: #selector(revealInFinder(_:)), keyEquivalent: "")
        revealItem.target = self
        revealItem.representedObject = fileURL
        revealItem.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
        revealItem.image?.size = NSSize(width: 14, height: 14)
        menu.addItem(revealItem)
    }

    // MARK: - Date Formatter

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    // MARK: - Actions

    @objc private func openFile(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func openWithApp(_ sender: NSMenuItem) {
        guard let appURL = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func revealInFinder(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

// MARK: - Thumbnail Preview View

/// サムネイルプレビューを表示するカスタムNSView
/// QuickLookThumbnailingで非同期にサムネイルを生成し描画する
final class ThumbnailPreviewView: NSView {

    private let fileURL: URL
    private var thumbnail: NSImage?
    private var isLoading = true

    private let previewMaxWidth: CGFloat
    private let previewMaxHeight: CGFloat
    private static let padding: CGFloat = 16.0

    init(fileURL: URL) {
        self.fileURL = fileURL
        let width = SettingsManager.shared.previewWidth
        self.previewMaxWidth = width
        self.previewMaxHeight = width * 0.75 // 4:3比率

        let totalHeight = previewMaxHeight + Self.padding * 2
        super.init(frame: NSRect(x: 0, y: 0, width: width + Self.padding * 2, height: totalHeight))
        autoresizingMask = [.width]

        loadThumbnail()
    }

    // キーフォーカスを拒否し、NSMenu内でのキー入力フリーズを防止
    override var acceptsFirstResponder: Bool { false }
    override func keyDown(with event: NSEvent) {}
    override func performKeyEquivalent(with event: NSEvent) -> Bool { false }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func loadThumbnail() {
        let size = CGSize(width: previewMaxWidth * 2, height: previewMaxHeight * 2)
        let request = QLThumbnailGenerator.Request(
            fileAt: fileURL,
            size: size,
            scale: 1.0,
            representationTypes: .all
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] representation, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                if let representation {
                    self.thumbnail = representation.nsImage
                }
                self.needsDisplay = true
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let pad = Self.padding

        if isLoading {
            let text = String.loc("preview.loading")
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
            let attrString = NSAttributedString(string: text, attributes: attributes)
            let textSize = attrString.size()
            let textX = (bounds.width - textSize.width) / 2
            let textY = (bounds.height - textSize.height) / 2
            attrString.draw(at: NSPoint(x: textX, y: textY))
            return
        }

        guard let thumbnail else {
            let icon = NSWorkspace.shared.icon(forFile: fileURL.path)
            let iconSize: CGFloat = 64
            let iconX = (bounds.width - iconSize) / 2
            let iconY = (bounds.height - iconSize) / 2
            icon.draw(in: NSRect(x: iconX, y: iconY, width: iconSize, height: iconSize))
            return
        }

        // サムネイル描画（アスペクト比を維持してセンタリング）
        let imgSize = thumbnail.size
        let maxW = previewMaxWidth
        let maxH = previewMaxHeight

        let scale = min(maxW / imgSize.width, maxH / imgSize.height, 1.0)
        let drawW = imgSize.width * scale
        let drawH = imgSize.height * scale
        let drawX = (bounds.width - drawW) / 2
        let drawY = pad + (maxH - drawH) / 2

        // 背景
        NSColor.quaternaryLabelColor.setFill()
        let bgRect = NSRect(x: pad, y: pad, width: bounds.width - pad * 2, height: maxH)
        let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: 6, yRadius: 6)
        bgPath.fill()

        thumbnail.draw(in: NSRect(x: drawX, y: drawY, width: drawW, height: drawH),
                        from: .zero,
                        operation: .sourceOver,
                        fraction: 1.0)
    }
}

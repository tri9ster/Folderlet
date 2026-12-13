import AppKit

/// ステータスバーボタン上に配置する透明なドロップゾーン
/// Finderからフォルダをドラッグ&ドロップで登録可能にする
final class StatusBarDropZone: NSView {

    /// フォルダがドロップされた時に呼ばれるコールバック
    var onDropFolderURL: ((URL) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    // MARK: - NSDraggingDestination

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard folderURL(from: sender) != nil else {
            return []
        }
        // ビジュアルフィードバック: ボタンをハイライト
        if let button = superview as? NSStatusBarButton {
            button.isHighlighted = true
        }
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        if let button = superview as? NSStatusBarButton {
            button.isHighlighted = false
        }
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        if let button = superview as? NSStatusBarButton {
            button.isHighlighted = false
        }
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        if let button = superview as? NSStatusBarButton {
            button.isHighlighted = false
        }

        guard let url = folderURL(from: sender) else {
            return false
        }

        onDropFolderURL?(url)
        return true
    }

    // MARK: - Private

    /// ドラッグ情報からフォルダURLを取得（フォルダでない場合はnil）
    private func folderURL(from info: NSDraggingInfo) -> URL? {
        guard let items = info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL], let url = items.first else {
            return nil
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return nil
        }

        return url
    }
}

import AppKit

/// 登録フォルダ一覧のCRUDとSecurity-Scoped Bookmark管理
final class FolderManager {
    static let shared = FolderManager()

    private let settings = SettingsManager.shared

    /// 現在アクセス権を保持しているURL一覧
    private var accessingURLs: [URL] = []

    private init() {}

    // MARK: - Bookmark Management

    /// 保存済みBookmarkからフォルダURLを復元する
    func restoreBookmarks() -> [URL] {
        let bookmarks = settings.folderBookmarks
        var urls: [URL] = []
        var updatedBookmarks: [Data] = []
        var changed = false

        for bookmarkData in bookmarks {
            do {
                var isStale = false
                let url = try URL(
                    resolvingBookmarkData: bookmarkData,
                    options: .withSecurityScope,
                    relativeTo: nil,
                    bookmarkDataIsStale: &isStale
                )

                if url.startAccessingSecurityScopedResource() {
                    accessingURLs.append(url)
                }

                if isStale {
                    // Stale Bookmarkの再生成を試みる
                    if let newBookmark = try? url.bookmarkData(
                        options: .withSecurityScope,
                        includingResourceValuesForKeys: nil,
                        relativeTo: nil
                    ) {
                        updatedBookmarks.append(newBookmark)
                        changed = true
                    } else {
                        changed = true
                        continue
                    }
                } else {
                    // Entitlementsがread-write に変更された場合、
                    // 既存のread-only Bookmarkを再生成して書き込み権限を取得
                    if let refreshedBookmark = try? url.bookmarkData(
                        options: .withSecurityScope,
                        includingResourceValuesForKeys: nil,
                        relativeTo: nil
                    ), refreshedBookmark != bookmarkData {
                        updatedBookmarks.append(refreshedBookmark)
                        changed = true
                    } else {
                        updatedBookmarks.append(bookmarkData)
                    }
                }

                urls.append(url)

            } catch {
                // Bookmark復元失敗 — スキップ
                changed = true
                continue
            }
        }

        if changed {
            settings.folderBookmarks = updatedBookmarks
        }

        return urls
    }

    /// フォルダ追加の結果
    enum AddFolderResult {
        case added(URL)
        case duplicate(URL)
        case cancelled
        case failed
    }

    /// 指定URLのフォルダを登録する（重複チェック・ブックマーク作成・保存）
    func addFolder(url: URL) -> AddFolderResult {
        // 重複チェック
        let existingURLs = restoreBookmarksWithoutAccessing()
        if existingURLs.contains(where: { $0.standardizedFileURL == url.standardizedFileURL }) {
            return .duplicate(url)
        }

        // Bookmark生成・保存
        do {
            let bookmarkData = try url.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            var bookmarks = settings.folderBookmarks
            bookmarks.append(bookmarkData)
            settings.folderBookmarks = bookmarks

            // アクセス権を取得
            if url.startAccessingSecurityScopedResource() {
                accessingURLs.append(url)
            }

            return .added(url)
        } catch {
            return .failed
        }
    }

    /// NSOpenPanelでフォルダを選択して登録する
    func addFolderViaOpenPanel() -> AddFolderResult {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String.loc("openPanel.add")
        panel.message = String.loc("openPanel.message")

        guard panel.runModal() == .OK, let url = panel.url else {
            return .cancelled
        }

        return addFolder(url: url)
    }

    /// フォルダを登録解除する
    func removeFolder(at url: URL) {
        let bookmarks = settings.folderBookmarks
        var newBookmarks: [Data] = []

        for bookmarkData in bookmarks {
            do {
                var isStale = false
                let bookmarkURL = try URL(
                    resolvingBookmarkData: bookmarkData,
                    options: .withSecurityScope,
                    relativeTo: nil,
                    bookmarkDataIsStale: &isStale
                )
                if bookmarkURL.standardizedFileURL != url.standardizedFileURL {
                    newBookmarks.append(bookmarkData)
                }
            } catch {
                // 復元できないBookmarkは削除
                continue
            }
        }

        settings.folderBookmarks = newBookmarks

        // アクセス権を解放
        if let index = accessingURLs.firstIndex(where: { $0.standardizedFileURL == url.standardizedFileURL }) {
            accessingURLs[index].stopAccessingSecurityScopedResource()
            accessingURLs.remove(at: index)
        }
    }

    /// 書き込み権限をテストし、不足している場合はNSOpenPanelで再選択を求める
    /// アプリ起動時に一度だけ呼び出す
    func migrateBookmarksIfNeeded() {
        let fm = FileManager.default
        var needsMigration = false

        // いずれかの登録フォルダに書き込み可能かテスト
        for url in accessingURLs {
            if !fm.isWritableFile(atPath: url.path) {
                needsMigration = true
                break
            }
        }

        guard needsMigration else { return }

        // 全フォルダを再登録
        let currentURLs = accessingURLs
        var newBookmarks: [Data] = []

        for url in currentURLs {
            // 既に書き込み可能ならBookmark再生成のみ試行
            if fm.isWritableFile(atPath: url.path) {
                if let bookmark = try? url.bookmarkData(
                    options: .withSecurityScope,
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                ) {
                    newBookmarks.append(bookmark)
                }
                continue
            }

            // 書き込み不可 → NSOpenPanelで再選択
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.directoryURL = url
            panel.message = String.loc("openPanel.migrateAccess \(url.lastPathComponent)")
            panel.prompt = String.loc("openPanel.grant")

            NSApp.activate(ignoringOtherApps: true)
            guard panel.runModal() == .OK, let newURL = panel.url else {
                // キャンセル → 既存Bookmarkを保持
                if let bookmark = try? url.bookmarkData(
                    options: .withSecurityScope,
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                ) {
                    newBookmarks.append(bookmark)
                }
                continue
            }

            // 新しいURLでBookmark再生成
            if let bookmark = try? newURL.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            ) {
                newBookmarks.append(bookmark)
            }
        }

        // 更新されたBookmarkを保存、アクセス権をリセット
        settings.folderBookmarks = newBookmarks
        for url in accessingURLs {
            url.stopAccessingSecurityScopedResource()
        }
        accessingURLs.removeAll()
    }

    /// 指定URLが現在アクセス権を保持しているいずれかのフォルダ配下にあるかチェックする
    func isUnderAccessedFolder(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        return accessingURLs.contains { path.hasPrefix($0.standardizedFileURL.path + "/") || path == $0.standardizedFileURL.path }
    }

    /// アプリ終了時にすべてのアクセス権を解放する
    func releaseAllAccess() {
        for url in accessingURLs {
            url.stopAccessingSecurityScopedResource()
        }
        accessingURLs.removeAll()
    }

    // MARK: - Private

    /// BookmarkからURLを復元する（アクセス権は取得しない）
    private func restoreBookmarksWithoutAccessing() -> [URL] {
        return settings.folderBookmarks.compactMap { data in
            var isStale = false
            return try? URL(
                resolvingBookmarkData: data,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
        }
    }
}

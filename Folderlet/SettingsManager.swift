import Foundation
import ServiceManagement

// MARK: - Localization Helper

extension String {
    /// アプリ内言語設定に基づいてローカライズされた文字列を返す
    static func loc(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: SettingsManager.shared.localizedBundle)
    }
}

extension Notification.Name {
    /// 設定画面を開き、最大項目数の入力欄にフォーカスする
    static let openSettingsFocusMaxItems = Notification.Name("openSettingsFocusMaxItems")
    /// 開いている設定画面で、最大項目数の入力欄にフォーカスする
    static let settingsFocusMaxItems = Notification.Name("settingsFocusMaxItems")
}

/// UserDefaultsベースの設定管理
final class SettingsManager {
    static let shared = SettingsManager()

    private let defaults = UserDefaults.standard

    // MARK: - Keys

    private enum Keys {
        static let folderBookmarks = "folderBookmarks"
        static let maxItems = "maxItems"
        static let excludeFolders = "excludeFolders"
        static let showFiles = "showFiles"
        static let showIcons = "showIcons"
        static let showHidden = "showHidden"
        static let showFileSize = "showFileSize"
        static let showModDate = "showModDate"
        static let sortOrder = "sortOrder"
        static let previewWidth = "previewWidth"
        static let appLanguage = "appLanguage"
        static let showFolderActions = "showFolderActions"
        static let folderActionsPosition = "folderActionsPosition"
        static let browsePackageContents = "browsePackageContents"
    }

    // MARK: - App Language

    enum AppLanguage: String, CaseIterable {
        case system = "system"
        case en = "en"
        case ja = "ja"

        var displayName: String {
            switch self {
            case .system: return String(localized: "settings.language.system", bundle: SettingsManager.shared.localizedBundle)
            case .en: return "English"
            case .ja: return "日本語"
            }
        }
    }

    /// アプリ内言語設定に基づくBundle
    var localizedBundle: Bundle {
        let lang = appLanguage
        guard lang != .system else { return .main }
        guard let path = Bundle.main.path(forResource: lang.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    // MARK: - Sort Order

    enum SortOrder: String, CaseIterable {
        case name = "name"
        case dateNewest = "dateNewest"
        case dateOldest = "dateOldest"
        case sizeLargest = "sizeLargest"
        case sizeSmallest = "sizeSmallest"

        var displayName: String {
            let bundle = SettingsManager.shared.localizedBundle
            switch self {
            case .name: return String(localized: "sort.name", bundle: bundle)
            case .dateNewest: return String(localized: "sort.dateNewest", bundle: bundle)
            case .dateOldest: return String(localized: "sort.dateOldest", bundle: bundle)
            case .sizeLargest: return String(localized: "sort.sizeLargest", bundle: bundle)
            case .sizeSmallest: return String(localized: "sort.sizeSmallest", bundle: bundle)
            }
        }
    }

    // MARK: - Folder Actions Position

    enum FolderActionsPosition: String, CaseIterable {
        case top = "top"
        case bottom = "bottom"

        var displayName: String {
            let bundle = SettingsManager.shared.localizedBundle
            switch self {
            case .top: return String(localized: "settings.folderActions.top", bundle: bundle)
            case .bottom: return String(localized: "settings.folderActions.bottom", bundle: bundle)
            }
        }
    }

    // MARK: - Default Values

    private static let defaultMaxItems = 20
    private static let defaultPreviewWidth: CGFloat = 512
    private static let defaultExcludeFolders: [String] = [
        ".Trash", ".Spotlight-V100", ".fseventsd", ".DS_Store",
        "__pycache__", ".git",
        ".DocumentRevisions-V100", ".TemporaryItems", ".VolumeIcon.icns"
    ]

    // MARK: - Properties

    var folderBookmarks: [Data] {
        get { defaults.array(forKey: Keys.folderBookmarks) as? [Data] ?? [] }
        set { defaults.set(newValue, forKey: Keys.folderBookmarks) }
    }

    var maxItems: Int {
        get {
            let value = defaults.integer(forKey: Keys.maxItems)
            return value > 0 ? value : SettingsManager.defaultMaxItems
        }
        set { defaults.set(newValue, forKey: Keys.maxItems) }
    }

    var excludeFolders: [String] {
        get { defaults.stringArray(forKey: Keys.excludeFolders) ?? SettingsManager.defaultExcludeFolders }
        set { defaults.set(newValue, forKey: Keys.excludeFolders) }
    }

    var showFiles: Bool {
        get {
            if defaults.object(forKey: Keys.showFiles) == nil { return true }
            return defaults.bool(forKey: Keys.showFiles)
        }
        set { defaults.set(newValue, forKey: Keys.showFiles) }
    }

    /// ファイル・フォルダ名の先頭にアイコンを表示するか
    var showIcons: Bool {
        get {
            if defaults.object(forKey: Keys.showIcons) == nil { return true }
            return defaults.bool(forKey: Keys.showIcons)
        }
        set { defaults.set(newValue, forKey: Keys.showIcons) }
    }

    var showHidden: Bool {
        get { defaults.bool(forKey: Keys.showHidden) }
        set { defaults.set(newValue, forKey: Keys.showHidden) }
    }

    var showFileSize: Bool {
        get { defaults.bool(forKey: Keys.showFileSize) }
        set { defaults.set(newValue, forKey: Keys.showFileSize) }
    }

    var showModDate: Bool {
        get { defaults.bool(forKey: Keys.showModDate) }
        set { defaults.set(newValue, forKey: Keys.showModDate) }
    }

    var sortOrder: SortOrder {
        get {
            let raw = defaults.string(forKey: Keys.sortOrder) ?? SortOrder.name.rawValue
            return SortOrder(rawValue: raw) ?? .name
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.sortOrder) }
    }

    /// プレビューの横幅（120〜480pt）
    var previewWidth: CGFloat {
        get {
            let value = defaults.double(forKey: Keys.previewWidth)
            return value > 0 ? CGFloat(value) : SettingsManager.defaultPreviewWidth
        }
        set { defaults.set(Double(newValue), forKey: Keys.previewWidth) }
    }

    /// アプリ内言語設定
    var appLanguage: AppLanguage {
        get {
            let raw = defaults.string(forKey: Keys.appLanguage) ?? AppLanguage.system.rawValue
            return AppLanguage(rawValue: raw) ?? .system
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.appLanguage) }
    }

    var browsePackageContents: Bool {
        get { defaults.bool(forKey: Keys.browsePackageContents) }
        set { defaults.set(newValue, forKey: Keys.browsePackageContents) }
    }

    var showFolderActions: Bool {
        get {
            if defaults.object(forKey: Keys.showFolderActions) == nil { return true }
            return defaults.bool(forKey: Keys.showFolderActions)
        }
        set { defaults.set(newValue, forKey: Keys.showFolderActions) }
    }

    var folderActionsPosition: FolderActionsPosition {
        get {
            let raw = defaults.string(forKey: Keys.folderActionsPosition) ?? FolderActionsPosition.top.rawValue
            return FolderActionsPosition(rawValue: raw) ?? .top
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.folderActionsPosition) }
    }

    /// ログイン時起動（SMAppServiceで管理、UserDefaultsは使わない）
    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            if newValue {
                try? SMAppService.mainApp.register()
            } else {
                SMAppService.mainApp.unregister { _ in }
            }
        }
    }

    // MARK: - Init

    private init() {
        registerDefaults()
    }

    private func registerDefaults() {
        defaults.register(defaults: [
            Keys.maxItems: SettingsManager.defaultMaxItems,
            Keys.showFiles: true,
            Keys.showIcons: true,
            Keys.showHidden: false,
            Keys.showFileSize: false,
            Keys.showModDate: false,
            Keys.sortOrder: SortOrder.name.rawValue,
            Keys.excludeFolders: SettingsManager.defaultExcludeFolders,
            Keys.previewWidth: Double(SettingsManager.defaultPreviewWidth),
            Keys.browsePackageContents: false,
            Keys.showFolderActions: true,
            Keys.folderActionsPosition: FolderActionsPosition.top.rawValue
        ])
    }
}

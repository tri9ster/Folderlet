import SwiftUI

/// SwiftUI設定画面
struct SettingsView: View {
    @State private var maxItems: Double
    @State private var showFiles: Bool
    @State private var showIcons: Bool
    @State private var showHidden: Bool
    @State private var browsePackageContents: Bool
    @State private var launchAtLogin: Bool
    @State private var showFileSize: Bool
    @State private var showModDate: Bool
    @State private var sortOrder: SettingsManager.SortOrder
    @State private var previewWidth: Double
    @State private var appLanguage: SettingsManager.AppLanguage
    @State private var showFolderActions: Bool
    @State private var folderActionsPosition: SettingsManager.FolderActionsPosition
    @State private var excludeFolders: [String]
    @State private var newExcludeFolder = ""
    @State private var folderURLs: [URL]
    @State private var languageRefreshID = UUID()
    @State private var selectedTab: SettingsTab = .general
    @FocusState private var maxItemsFieldFocused: Bool

    private enum SettingsTab: Hashable {
        case general, folders, exclude
    }

    /// 最大項目数の上限・下限
    private static let maxItemsRange = 5...1024
    private let focusMaxItemsOnAppear: Bool

    private let settings = SettingsManager.shared
    private let folderManager = FolderManager.shared
    var onMenuRebuildNeeded: (() -> Void)?

    init(focusMaxItemsOnAppear: Bool = false, onMenuRebuildNeeded: (() -> Void)? = nil) {
        self.focusMaxItemsOnAppear = focusMaxItemsOnAppear
        let s = SettingsManager.shared
        _maxItems = State(initialValue: Double(s.maxItems))
        _showFiles = State(initialValue: s.showFiles)
        _showIcons = State(initialValue: s.showIcons)
        _showHidden = State(initialValue: s.showHidden)
        _browsePackageContents = State(initialValue: s.browsePackageContents)
        _launchAtLogin = State(initialValue: s.launchAtLogin)
        _showFileSize = State(initialValue: s.showFileSize)
        _showModDate = State(initialValue: s.showModDate)
        _sortOrder = State(initialValue: s.sortOrder)
        _previewWidth = State(initialValue: Double(s.previewWidth))
        _appLanguage = State(initialValue: s.appLanguage)
        _showFolderActions = State(initialValue: s.showFolderActions)
        _folderActionsPosition = State(initialValue: s.folderActionsPosition)
        _excludeFolders = State(initialValue: s.excludeFolders)
        _folderURLs = State(initialValue: FolderManager.shared.restoreBookmarks())
        self.onMenuRebuildNeeded = onMenuRebuildNeeded
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab
                .tabItem {
                    Label(String.loc("tab.general"), systemImage: "gear")
                }
                .tag(SettingsTab.general)

            foldersTab
                .tabItem {
                    Label(String.loc("tab.folders"), systemImage: "folder")
                }
                .tag(SettingsTab.folders)

            excludeTab
                .tabItem {
                    Label(String.loc("tab.exclude"), systemImage: "eye.slash")
                }
                .tag(SettingsTab.exclude)
        }
        .padding()
        .frame(minWidth: 460, minHeight: 360)
        .id(languageRefreshID)
        .onAppear {
            if focusMaxItemsOnAppear { focusMaxItems() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .settingsFocusMaxItems)) { _ in
            focusMaxItems()
        }
    }

    /// 一般タブに切り替え、最大項目数の入力欄にフォーカスする
    private func focusMaxItems() {
        selectedTab = .general
        // タブの切り替えと画面の表示が済んでからフォーカスする
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            maxItemsFieldFocused = true
        }
    }

    /// 入力欄用: 最大項目数を整数で読み書きし、範囲内に収める
    private var maxItemsValue: Binding<Int> {
        Binding(
            get: { Int(maxItems) },
            set: { newValue in
                let clamped = min(max(newValue, Self.maxItemsRange.lowerBound), Self.maxItemsRange.upperBound)
                maxItems = Double(clamped)
            }
        )
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section {
                Picker(String.loc("settings.language"), selection: $appLanguage) {
                    ForEach(SettingsManager.AppLanguage.allCases, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .onChange(of: appLanguage) { _, newValue in
                    settings.appLanguage = newValue
                    languageRefreshID = UUID()
                    onMenuRebuildNeeded?()
                }
            }

            Section {
                HStack {
                    Text(String.loc("settings.maxItems"))
                    Slider(
                        value: $maxItems,
                        in: Double(Self.maxItemsRange.lowerBound)...Double(Self.maxItemsRange.upperBound),
                        step: 5
                    )
                    TextField("", value: maxItemsValue, format: .number.grouping(.never))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 56)
                        .focused($maxItemsFieldFocused)
                }
                .onChange(of: maxItems) { _, newValue in
                    settings.maxItems = Int(newValue)
                    onMenuRebuildNeeded?()
                }

                Toggle(String.loc("settings.showFiles"), isOn: $showFiles)
                    .onChange(of: showFiles) { _, newValue in
                        settings.showFiles = newValue
                        onMenuRebuildNeeded?()
                    }

                Toggle(String.loc("settings.showIcons"), isOn: $showIcons)
                    .onChange(of: showIcons) { _, newValue in
                        settings.showIcons = newValue
                        onMenuRebuildNeeded?()
                    }

                Toggle(String.loc("settings.showHidden"), isOn: $showHidden)
                    .onChange(of: showHidden) { _, newValue in
                        settings.showHidden = newValue
                        onMenuRebuildNeeded?()
                    }

                Toggle(String.loc("settings.browsePackageContents"), isOn: $browsePackageContents)
                    .onChange(of: browsePackageContents) { _, newValue in
                        settings.browsePackageContents = newValue
                        onMenuRebuildNeeded?()
                    }

                Toggle(String.loc("settings.showFolderActions"), isOn: $showFolderActions)
                    .onChange(of: showFolderActions) { _, newValue in
                        settings.showFolderActions = newValue
                        onMenuRebuildNeeded?()
                    }

                Picker(String.loc("settings.folderActionsPosition"), selection: $folderActionsPosition) {
                    ForEach(SettingsManager.FolderActionsPosition.allCases, id: \.self) { pos in
                        Text(pos.displayName).tag(pos)
                    }
                }
                .disabled(!showFolderActions)
                .onChange(of: folderActionsPosition) { _, newValue in
                    settings.folderActionsPosition = newValue
                    onMenuRebuildNeeded?()
                }

                Toggle(String.loc("settings.launchAtLogin"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        settings.launchAtLogin = newValue
                    }
            }

            Section(String.loc("settings.section.fileInfo")) {
                Toggle(String.loc("settings.showFileSize"), isOn: $showFileSize)
                    .onChange(of: showFileSize) { _, newValue in
                        settings.showFileSize = newValue
                        onMenuRebuildNeeded?()
                    }

                Toggle(String.loc("settings.showModDate"), isOn: $showModDate)
                    .onChange(of: showModDate) { _, newValue in
                        settings.showModDate = newValue
                        onMenuRebuildNeeded?()
                    }

                Picker(String.loc("settings.sortOrder"), selection: $sortOrder) {
                    ForEach(SettingsManager.SortOrder.allCases, id: \.self) { order in
                        Text(order.displayName).tag(order)
                    }
                }
                .onChange(of: sortOrder) { _, newValue in
                    settings.sortOrder = newValue
                    onMenuRebuildNeeded?()
                }
            }

            Section(String.loc("settings.section.preview")) {
                HStack {
                    Text(String.loc("settings.previewWidth"))
                    Slider(value: $previewWidth, in: 120...1024, step: 20)
                    Text(verbatim: "\(Int(previewWidth))pt")
                        .monospacedDigit()
                        .frame(width: 50, alignment: .trailing)
                }
                .onChange(of: previewWidth) { _, newValue in
                    settings.previewWidth = CGFloat(newValue)
                    onMenuRebuildNeeded?()
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Folders Tab

    private var foldersTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(String.loc("settings.registeredFolders"))
                .font(.headline)

            List {
                ForEach(folderURLs, id: \.self) { url in
                    HStack {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text(url.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button(role: .destructive) {
                            removeFolder(url)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(minHeight: 150)
        }
        .padding()
    }

    // MARK: - Exclude Tab

    private var excludeTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(String.loc("settings.excludeNames"))
                .font(.headline)

            Text(String.loc("settings.excludeNames.hiddenNote"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            List {
                ForEach(excludeFolders, id: \.self) { name in
                    HStack {
                        Text(name)
                        Spacer()
                        Button(role: .destructive) {
                            excludeFolders.removeAll { $0 == name }
                            settings.excludeFolders = excludeFolders
                            onMenuRebuildNeeded?()
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(minHeight: 150)

            HStack {
                TextField(String.loc("settings.excludeAdd.placeholder"), text: $newExcludeFolder)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { addExcludeFolder() }

                Button(String.loc("settings.excludeAdd.button")) { addExcludeFolder() }
                    .disabled(newExcludeFolder.isEmpty)
            }
        }
        .padding()
    }

    // MARK: - Helpers

    private func removeFolder(_ url: URL) {
        folderManager.removeFolder(at: url)
        folderURLs.removeAll { $0.standardizedFileURL == url.standardizedFileURL }
        onMenuRebuildNeeded?()
    }

    private func addExcludeFolder() {
        let name = newExcludeFolder.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !excludeFolders.contains(name) else { return }
        excludeFolders.append(name)
        settings.excludeFolders = excludeFolders
        newExcludeFolder = ""
        onMenuRebuildNeeded?()
    }
}

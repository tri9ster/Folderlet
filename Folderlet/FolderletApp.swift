import SwiftUI

@main
struct FolderletApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // メニューバー常駐アプリのため、Windowは表示しない
        Settings {
            EmptyView()
        }
    }
}

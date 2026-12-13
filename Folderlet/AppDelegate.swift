import AppKit

/// アプリのライフサイクル管理
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // StatusBarControllerを初期化
        statusBarController = StatusBarController()
    }

    func applicationWillTerminate(_ notification: Notification) {
        FolderManager.shared.releaseAllAccess()
    }
}

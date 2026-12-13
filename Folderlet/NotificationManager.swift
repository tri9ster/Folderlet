import UserNotifications

/// UNUserNotificationCenterの管理
final class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()
    private var authorizationStatus: UNAuthorizationStatus?

    private init() {}

    /// 通知を送信（未許可の場合は許可リクエスト後に送信）
    func send(title: String, body: String) {
        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }

            switch settings.authorizationStatus {
            case .authorized:
                self.deliverNotification(title: title, body: body)
            case .notDetermined:
                // 初回: 許可リクエスト → 許可されたら送信
                self.center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    if granted {
                        self.deliverNotification(title: title, body: body)
                    }
                }
            default:
                // .denied / .provisional / .ephemeral — 送信しない
                break
            }
        }
    }

    private func deliverNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        center.add(request)
    }
}

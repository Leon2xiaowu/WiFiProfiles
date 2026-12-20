import Foundation
import UserNotifications

extension Controller: UNUserNotificationCenterDelegate {
    func configureNotifications() {
        // The standalone SwiftPM executable has no application bundle.
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().delegate = self
        if CommandLine.arguments.contains("--test-notification") {
            let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "未知"
            sendNotification(title: "WiFiProfiles 图标测试（构建 \(build)）",
                             body: "请查看左侧是否显示蓝色 Wi-Fi 齿轮图标。")
        }
    }

    func notifyApplied(_ profile: Profile, source: ProfileSource) {
        let message = source.notification(for: profile)
        sendNotification(title: message.title, body: message.body)
    }

    private func sendNotification(title: String, body: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, error in
            if let error {
                AppLog.app.error("请求通知授权失败，错误码 \((error as NSError).code)")
                return
            }
            guard granted else {
                AppLog.app.info("通知未获授权，跳过配置提醒")
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request) { error in
                if let error {
                    AppLog.app.error("发送配置通知失败，错误码 \((error as NSError).code)")
                } else {
                    AppLog.app.notice("通知已提交")
                }
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}

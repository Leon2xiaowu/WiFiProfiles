import Foundation
import UserNotifications

extension Controller: UNUserNotificationCenterDelegate {
    func configureNotifications() {
        // The standalone SwiftPM executable has no application bundle.
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    func notifyApplied(automatic: Bool) {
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
            content.title = "Wi-Fi 配置已应用"
            content.body = automatic ? "IPv4 已设为自动获取（DHCP）。" : "IPv4 已设为手动配置。"
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(request) { error in
                if let error {
                    AppLog.app.error("发送配置通知失败，错误码 \((error as NSError).code)")
                }
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}

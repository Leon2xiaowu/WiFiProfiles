import Foundation

@main
struct NotificationChecks {
    static func main() {
        var office = Profile(ssid: "办公室", automatic: false, ip: "192.168.1.9",
                             router: "192.168.1.1", dns: "1.1.1.1")
        let saved = ProfileSource.saved.notification(for: office)
        precondition(saved.title == "已连接「办公室」")
        precondition(saved.body == "已应用保存的配置：固定 IPv4，自定义 DNS。")
        let unknown = ProfileSource.fallback.notification(for: Profile(ssid: "Guest\nWiFi"))
        precondition(unknown.title == "已连接「Guest WiFi」")
        precondition(unknown.body == "未保存此网络，已切换到默认配置：自动获取 IPv4（DHCP），自动 DNS。")
        office.automatic = true
        precondition(ProfileSource.manual.notification(for: office).body == "已手动应用配置：自动获取 IPv4（DHCP），自定义 DNS。")
        office.automatic = false
        office.dns = ""
        precondition(ProfileSource.saved.notification(for: office).body == "已应用保存的配置：固定 IPv4，自动 DNS。")
        print("Profile notification checks passed")
    }
}

import Foundation

enum ProfileSource {
    case saved, fallback, manual

    func notification(for profile: Profile) -> (title: String, body: String) {
        // Keep an SSID with embedded line breaks on one line in the banner.
        let name = profile.ssid.components(separatedBy: .newlines).joined(separator: " ")
        let action: String
        switch self {
        case .saved: action = "已应用保存的配置"
        case .fallback: action = "未保存此网络，已切换到默认配置"
        case .manual: action = "已手动应用配置"
        }
        let ipv4 = profile.automatic ? "自动获取 IPv4（DHCP）" : "固定 IPv4"
        let dns = profile.servers.isEmpty ? "自动 DNS" : "自定义 DNS"
        return ("已连接「\(name)」", "\(action)：\(ipv4)，\(dns)。")
    }
}

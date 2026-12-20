import Foundation
import Security
import SystemConfiguration
import CoreWLAN

struct Link: Equatable {
    let name: String
    let device: String
    static func read() -> Link? {
        guard let wifi = CWWiFiClient.shared().interface(), let device = wifi.interfaceName,
              let name = wifi.ssid(), !name.isEmpty else { return nil }
        return Link(name: name, device: device)
    }
}

extension Profile {
    var servers: [String] {
        dns.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    func settings(ip: NSDictionary, resolver: NSDictionary) -> (NSDictionary, NSDictionary) {
        let v = ip.mutableCopy() as! NSMutableDictionary
        let d = resolver.mutableCopy() as! NSMutableDictionary
        v["ConfigMethod"] = automatic ? "DHCP" : "Manual"
        v["Addresses"] = automatic ? nil : [self.ip]
        v["SubnetMasks"] = automatic ? nil : [mask]
        v["Router"] = automatic ? nil : router
        d["ServerAddresses"] = servers.isEmpty ? nil : servers
        return (v, d)
    }
}

struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

final class NetworkWriter {
    static let appliedMessage = "已应用"
    private var authorization: AuthorizationRef?
    deinit {
        if let authorization { AuthorizationFree(authorization, []) }
    }

    func apply(_ profile: Profile, to link: Link) throws -> String {
        guard profile.valid, profile.ssid == link.name else { throw Failure("配置无效或网络不匹配") }
        #if DAEMON
        let session = SCPreferencesCreate(nil, "WiFiProfiles" as CFString, nil)
        #else
        if authorization == nil {
            guard AuthorizationCreate(nil, nil, [], &authorization) == errAuthorizationSuccess else {
                throw Failure("无法初始化系统授权")
            }
        }
        let session = SCPreferencesCreateWithAuthorization(nil, "WiFiProfiles" as CFString, nil, authorization)
        #endif
        guard let prefs = session,
              SCPreferencesLock(prefs, false) else { throw Failure("未获授权或网络设置正在使用中，请重试") }
        defer { SCPreferencesUnlock(prefs) }
        guard let set = SCNetworkSetCopyCurrent(prefs),
              let services = SCNetworkSetCopyServices(set) as? [SCNetworkService],
              let service = services.first(where: { s in
                  guard SCNetworkServiceGetEnabled(s), let i = SCNetworkServiceGetInterface(s) else { return false }
                  return SCNetworkInterfaceGetBSDName(i) as String? == link.device
              }),
              let v = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeIPv4),
              let d = SCNetworkServiceCopyProtocol(service, kSCNetworkProtocolTypeDNS),
              SCNetworkProtocolGetEnabled(v), SCNetworkProtocolGetEnabled(d)
        else { throw Failure("未找到已启用的 Wi-Fi IPv4 和 DNS 服务") }

        let oldV = SCNetworkProtocolGetConfiguration(v)
        let oldD = SCNetworkProtocolGetConfiguration(d)
        let ip = oldV as NSDictionary? ?? [:]
        let dns = oldD as NSDictionary? ?? [:]
        let (nextV, nextD) = profile.settings(ip: ip, resolver: dns)
        func stillConnected() -> Bool {
            #if DAEMON
            guard let wifi = CWWiFiClient.shared().interface(), wifi.interfaceName == link.device,
                  wifi.powerOn(), wifi.wlanChannel() != nil else { return false }
            // Location permission belongs to the GUI. Check SSID here when available.
            return wifi.ssid().map { $0 == link.name } ?? true
            #else
            return Link.read() == link
            #endif
        }
        guard stillConnected() else { throw Failure("网络已变化，已取消") }
        if ip == nextV && dns == nextD { return "配置已匹配" }
        guard SCNetworkProtocolSetConfiguration(v, nextV),
              SCNetworkProtocolSetConfiguration(d, nextD),
              SCPreferencesCommitChanges(prefs) else { throw Failure("无法写入网络设置，请检查授权") }
        guard stillConnected(), SCPreferencesApplyChanges(prefs) else {
            let restored = SCNetworkProtocolSetConfiguration(v, oldV)
                && SCNetworkProtocolSetConfiguration(d, oldD)
                && SCPreferencesCommitChanges(prefs) && SCPreferencesApplyChanges(prefs)
            throw Failure(restored ? "应用失败，已恢复原配置" : "恢复失败，请检查系统网络设置")
        }
        return Self.appliedMessage
    }
}

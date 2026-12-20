import Foundation
import CoreWLAN
import SystemConfiguration

final class Service: NSObject, NSXPCListenerDelegate, NetworkProtocol {
    private func isConsoleUser(_ connection: NSXPCConnection?) -> Bool {
        var uid: uid_t = 0
        guard SCDynamicStoreCopyConsoleUser(nil, &uid, nil) != nil, uid != 0 else { return false }
        return connection?.effectiveUserIdentifier == uid
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
        guard isConsoleUser(c) else {
            AppLog.service.error("拒绝非当前授权用户的连接")
            return false
        }
        c.setCodeSigningRequirement("identifier \"local.leon.WiFiProfiles\" and " + signer)
        c.exportedInterface = NSXPCInterface(with: NetworkProtocol.self)
        c.exportedObject = self
        c.resume()
        return true
    }

    func probe(_ reply: @escaping (Bool, String) -> Void) {
        AppLog.service.notice("收到服务探测请求")
        reply(geteuid() == 0, "网络服务已连接")
    }

    func configure(_ data: Data, device: String, reply: @escaping (Bool, String) -> Void) {
        guard isConsoleUser(NSXPCConnection.current()), geteuid() == 0, data.count <= 4096,
              let p = try? JSONDecoder().decode(Profile.self, from: data), p.valid,
              p.ssid.utf8.count <= 32, p.servers.count <= 16,
              !data.isEmpty, !([p.ip,p.mask,p.router,p.dns].contains { $0.utf8.contains(0) }),
              CWWiFiClient.shared().interface()?.interfaceName == device else {
            AppLog.service.error("配置请求未通过校验")
            reply(false, "请求不符合 Wi-Fi 配置限制")
            return
        }
        do { reply(true, try NetworkWriter().apply(p, to: Link(name: p.ssid, device: device))) }
        catch {
            AppLog.service.error("后台写入网络配置失败")
            reply(false, error.localizedDescription)
        }
    }
}

@main struct Main {
    static func main() {
        AppLog.service.notice("网络服务启动")
        let listener = NSXPCListener(machServiceName: serviceID)
        let service = Service()
        listener.delegate = service
        listener.resume()
        withExtendedLifetime(service) { dispatchMain() }
    }
}

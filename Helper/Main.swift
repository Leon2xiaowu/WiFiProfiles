import Foundation
import CoreWLAN
import SystemConfiguration

final class Service: NSObject, NSXPCListenerDelegate, NetworkProtocol {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
        guard c.effectiveUserIdentifier == ownerUID,
              SCDynamicStoreCopyConsoleUser(nil, nil, nil) as String? == NSUserNameForOwner else { return false }
        c.setCodeSigningRequirement("identifier \"local.leon.WiFiProfiles\" and " + signer)
        c.exportedInterface = NSXPCInterface(with: NetworkProtocol.self)
        c.exportedObject = self
        c.resume()
        return true
    }

    func probe(_ reply: @escaping (Bool, String) -> Void) {
        reply(geteuid() == 0, "网络服务已连接")
    }

    func configure(_ data: Data, device: String, reply: @escaping (Bool, String) -> Void) {
        guard geteuid() == 0, data.count <= 4096,
              let p = try? JSONDecoder().decode(Profile.self, from: data), p.valid,
              p.ssid.utf8.count <= 32, p.servers.count <= 16,
              !data.isEmpty, !([p.ip,p.mask,p.router,p.dns].contains { $0.utf8.contains(0) }),
              CWWiFiClient.shared().interface()?.interfaceName == device else {
            reply(false, "请求不符合 Wi-Fi 配置限制")
            return
        }
        do { reply(true, try NetworkWriter().apply(p, to: Link(name: p.ssid, device: device))) }
        catch { reply(false, error.localizedDescription) }
    }
}

@main struct Main {
    static func main() {
        let listener = NSXPCListener(machServiceName: serviceID)
        let service = Service()
        listener.delegate = service
        listener.resume()
        withExtendedLifetime(service) { dispatchMain() }
    }
}

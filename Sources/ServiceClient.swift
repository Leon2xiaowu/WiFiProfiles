import Foundation
import ServiceManagement

enum ServiceClient {
    static let daemon = SMAppService.daemon(plistName: serviceID + ".plist")

    static func call(_ profile: Profile? = nil, link: Link? = nil) throws -> String {
        var succeeded = false
        defer {
            if !succeeded { AppLog.service.error("网络服务调用失败") }
        }
        let c = NSXPCConnection(machServiceName: serviceID, options: .privileged)
        c.setCodeSigningRequirement("identifier \"" + serviceID + "\" and " + signer)
        c.remoteObjectInterface = NSXPCInterface(with: NetworkProtocol.self)
        c.resume()
        defer { c.invalidate() }
        let done = DispatchSemaphore(value: 0)
        var result = (false, "网络服务无响应")
        let reply: (Bool, String) -> Void = { ok, message in
            result = (ok, message)
            done.signal()
        }
        guard let proxy = c.remoteObjectProxyWithErrorHandler({ reply(false, $0.localizedDescription) }) as? NetworkProtocol else {
            throw Failure("网络服务连接失败")
        }
        if let profile, let link {
            guard profile.valid, profile.ssid == link.name, Link.read() == link else { throw Failure("连接已变化") }
            proxy.configure(try JSONEncoder().encode(profile), device: link.device, reply: reply)
        } else { proxy.probe(reply) }
        guard done.wait(timeout: .now() + 10) == .success else {
            AppLog.service.error("等待网络服务响应超时")
            throw Failure("网络服务超时")
        }
        guard result.0 else { throw Failure(result.1) }
        succeeded = true
        if profile == nil { AppLog.service.notice("网络服务探测成功") }
        return result.1
    }
}

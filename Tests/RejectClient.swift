import Foundation
@main struct Probe {
    static func main() {
        let c = NSXPCConnection(machServiceName: serviceID, options: .privileged)
        c.remoteObjectInterface = NSXPCInterface(with: NetworkProtocol.self)
        c.resume()
        let proxy = c.remoteObjectProxyWithErrorHandler { error in
            print("rejected",error.localizedDescription)
            exit(0)
        } as! NetworkProtocol
        proxy.probe { _, _ in print("unexpected acceptance"); exit(1) }
        alarm(5)
        dispatchMain()
    }
}

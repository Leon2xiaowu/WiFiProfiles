import Foundation

@main struct Addresses {
    static func main() throws {
        let n = AddressCheck.number
        let net = AddressCheck(local: n("192.168.3.79")!, mask: n("255.255.255.0")!, gateway: n("192.168.3.11"), device: "en0")
        var p = Profile(ssid: "test", automatic: false, ip: "192.168.3.78", router: "192.168.3.11", dns: "192.168.3.80")
        precondition(net.candidates(p) == ["192.168.3.81","192.168.3.82","192.168.3.83"])
        p.ip = "192.168.3.254"
        precondition(net.candidates(p).first == "192.168.3.1")
        p.ip = "192.168.3.10"
        precondition(net.candidates(p).first == "192.168.3.12")
        p.ip = "192.168.4.1"
        precondition(net.candidates(p).isEmpty)
        let own = try net.check("192.168.3.79")
        precondition(own == .current)
        print("Address checks passed")
        if CommandLine.arguments.contains("--local-test") {
            let test = AddressCheck(local: net.local, mask: net.mask, gateway: nil, device: net.device)
            print("gateway",try test.check("192.168.3.11"))
            do { print("candidate",try test.check("192.168.3.80")) } catch { print(error); exit(1) }
        }
    }
}

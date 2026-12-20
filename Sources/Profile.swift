import Foundation

struct Profile: Codable, Equatable {
    var ssid = ""
    var automatic = true
    var ip = ""
    var mask = "255.255.255.0"
    var router = ""
    var dns = ""

    var valid: Bool {
        func ipv4(_ value: String) -> Bool {
            var addr = in_addr()
            return inet_pton(AF_INET, value, &addr) == 1
        }
        if !automatic {
            func number(_ value: String) -> UInt32? {
                var addr = in_addr()
                guard ipv4(value), inet_pton(AF_INET, value, &addr) == 1 else { return nil }
                return UInt32(bigEndian: addr.s_addr)
            }
            guard let host = number(ip), let gateway = number(router), let bits = number(mask),
                  bits != 0, host != gateway, host & bits == gateway & bits else { return false }
            let wildcard = ~bits
            guard wildcard & (wildcard &+ 1) == 0 else { return false }
            for address in [host, gateway] {
                let local = address & wildcard
                guard address >> 24 != 0, address >> 24 != 127, address >> 24 < 224,
                      wildcard == 1 || (local != 0 && local != wildcard) else { return false }
            }
        }
        return !ssid.trimmingCharacters(in: .whitespaces).isEmpty &&
            (dns.isEmpty || dns.components(separatedBy: ",").allSatisfy {
                ipv4($0.trimmingCharacters(in: .whitespaces))
            })
    }
}

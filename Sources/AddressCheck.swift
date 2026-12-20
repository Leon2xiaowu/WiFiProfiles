import Foundation
import SystemConfiguration

struct AddressCheck: Equatable {
    enum Result: Equatable {
        case current, occupied, tentative
    }
    let local: UInt32
    let mask: UInt32
    let gateway: UInt32?
    let device: String

    static func number(_ text: String) -> UInt32? {
        var value = in_addr()
        guard !text.utf8.contains(0), inet_pton(AF_INET, text, &value) == 1 else { return nil }
        return UInt32(bigEndian: value.s_addr)
    }

    static func string(_ value: UInt32) -> String {
        var address = in_addr(s_addr: value.bigEndian)
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        inet_ntop(AF_INET, &address, &buffer, socklen_t(buffer.count))
        return String(cString: buffer)
    }

    static func live(_ link: Link) throws -> AddressCheck {
        guard Link.read() == link,
              let store = SCDynamicStoreCreate(nil, "WiFiProfiles" as CFString, nil, nil),
              let info = SCDynamicStoreCopyValue(store, "State:/Network/Interface/\(link.device)/IPv4" as CFString) as? [String: Any],
              let ip = (info["Addresses"] as? [String])?.first.flatMap(number),
              let bits = (info["SubnetMasks"] as? [String])?.first.flatMap(number), bits != 0 else {
            throw Failure("当前 Wi-Fi 无可用 IPv4，无法检测")
        }
        let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any]
        return AddressCheck(local: ip, mask: bits, gateway: (global?["Router"] as? String).flatMap(number), device: link.device)
    }

    func contains(_ address: UInt32) -> Bool {
        address & mask == local & mask && address != local & mask && address != local | ~mask
    }

    func candidates(_ p: Profile) -> [String] {
        guard let start = Self.number(p.ip), contains(start), Self.number(p.mask) == mask,
              let router = Self.number(p.router), contains(router) else { return [] }
        let skip = Set([start, local, router] + [gateway].compactMap { $0 } + p.servers.compactMap(Self.number))
        let end = local | ~mask
        var next = start
        var result = [String]()
        for _ in 0..<(skip.count + 3) {
            next = next == end - 1 ? (local & mask) + 1 : next + 1
            if next == start { break }
            if !skip.contains(next) { result.append(Self.string(next)) }
            if result.count == 3 { break }
        }
        return result
    }

    private func run(_ path: String, _ args: [String]) throws -> (Int32, String) {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        process.environment = ["LC_ALL": "C"]
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: bytes, as: UTF8.self))
    }

    func check(_ ip: String) throws -> Result {
        guard let address = Self.number(ip), contains(address) else { throw Failure("仅能检测当前 Wi-Fi 子网的主机地址") }
        if address == local { return .current }
        if address == gateway { return .occupied }
        let (code, output) = try run("/sbin/ping", ["-b", device, "-S", Self.string(local), "-n", "-q", "-c", "2", "-W", "750", "-t", "3", ip])
        if code == 0 { return .occupied }
        guard code == 2, !output.replacingOccurrences(of: "ping: sendto: Host is down", with: "").contains("ping:"), output.contains("2 packets transmitted") else {
            throw Failure("探测失败，无法判断占用情况")
        }
        let (status, entry) = try run("/usr/sbin/arp", ["-n", "-i", device, ip])
        if status == 1, entry.contains("-- no entry on " + device), !output.contains("ping:") {
            return .tentative
        }
        guard status == 0, entry.contains(" on " + device + " "), entry.contains(" at ") else {
            throw Failure("未取得本地 ARP 记录，无法判断")
        }
        return entry.contains("(incomplete)") ? .tentative : .occupied
    }
}

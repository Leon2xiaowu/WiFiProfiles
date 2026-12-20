import Foundation

@main
struct Checks {
    static func main() {
        var p = Profile(ssid: "test", automatic: false, ip: "192.168.1.9",
                        router: "192.168.1.1", dns: "1.1.1.1, 8.8.8.8")
        precondition(p.valid)
        let (v,d) = p.settings(ip: ["Extra": true], resolver: ["SearchDomains": ["home"]])
        precondition(v["Addresses"] as? [String] == [p.ip])
        precondition(d["ServerAddresses"] as? [String] == ["1.1.1.1","8.8.8.8"])
        let (a,b) = Profile(ssid: "other").settings(ip: v, resolver: d)
        precondition(a == ["ConfigMethod": "DHCP", "Extra": true] as NSDictionary)
        precondition(b == ["SearchDomains": ["home"]] as NSDictionary)
        p.mask = "255.0.255.0"
        precondition(!p.valid)
        p.mask = "255.255.255.0"
        p.ip = "192.168.2.1"
        precondition(!p.valid)
        p.automatic = true
        p.dns = "999.1.1.1"
        precondition(!p.valid)
        print("Profile checks passed")
    }
}

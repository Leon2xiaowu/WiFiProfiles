import Foundation

let serviceID = "local.leon.WiFiProfiles.network"
@objc(WFPNetworkProtocol) protocol NetworkProtocol {
    func configure(_ data: Data, device: String, reply: @escaping (Bool, String) -> Void)
    func probe(_ reply: @escaping (Bool, String) -> Void)
}

#if SWIFT_PACKAGE
// Only build.sh embeds a matched, signed daemon. Do not trust any service in a bare package build.
let signer = "never"
#endif

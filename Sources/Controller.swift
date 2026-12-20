import SwiftUI
import CoreLocation
import ServiceManagement

final class Controller: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let location = CLLocationManager()
    @Published var locationLabel = "请求定位权限"

    func requestLocation() {
        NSApp.activate(ignoringOtherApps: true)
        if location.authorizationStatus == .notDetermined && locationLabel == "请求定位权限" {
            status = "已请求定位授权。若未弹窗，请打开定位设置。"
            locationLabel = "打开定位设置"
            location.requestWhenInUseAuthorization()
        } else {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .notDetermined: return
        case .denied, .restricted:
            locationLabel = "打开定位设置"
            status = "定位不可用，请检查系统定位服务和 WiFiProfiles 权限。"
        default:
            locationLabel = "打开定位设置"
            poll()
            status = link == nil ? "定位已授权，请确认已连接 Wi-Fi。" : "定位已授权"
        }
    }

    @Published var link: Link?
    @Published var status = ""
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var busy = false
    @Published var enabled = UserDefaults.standard.bool(forKey: "switch") {
        didSet { UserDefaults.standard.set(enabled, forKey: "switch"); reset() }
    }
    @Published var fallback = UserDefaults.standard.bool(forKey: "fallback") {
        didSet { UserDefaults.standard.set(fallback, forKey: "fallback"); reset() }
    }
    private let writer = NetworkWriter()
    private var handled = false
    private var timer: Timer?

    override init() {
        super.init()
        location.delegate = self
        if CommandLine.arguments.contains("--request-location") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.requestLocation() }
        }
        poll()
        timer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.poll() }
    }
    func reset() {
        handled = false
        status = ""
    }
    func poll() {
        let now = Link.read()
        if link != now {
            link = now
            reset()
            return
        }
        guard enabled, !busy, !handled, let now else { return }
        handled = true
        let bytes = UserDefaults.standard.data(forKey: "profiles") ?? Data("{}".utf8)
        guard let items = try? JSONDecoder().decode([String: Profile].self, from: bytes) else {
            status = "无法读取配置，已暂停切换"
            return
        }
        if let saved = items[now.name] { apply(saved) }
        else if fallback { apply(Profile(ssid: now.name)) }
        else { status = "无匹配配置，保留系统设置" }
    }

    func apply(_ profile: Profile) {
        guard let target = link, !busy else { return }
        handled = true
        busy = true
        status = "正在申请授权并检查配置…"
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let message: String
            do { message = try writer.apply(profile, to: target) + " · " + target.name }
            catch { message = error.localizedDescription }
            DispatchQueue.main.async { [self] in
                busy = false
                status = message
            }
        }
    }

    func setLogin(_ on: Bool) {
        let app = SMAppService.mainApp
        do {
            if on { try app.register() } else { try app.unregister() }
            status = app.status == .requiresApproval ? "请在系统设置的登录项中允许启动" : ""
        } catch { status = error.localizedDescription }
        login = app.status == .enabled
    }
}

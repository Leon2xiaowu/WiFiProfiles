import SwiftUI
import CoreWLAN
import CoreLocation
import ServiceManagement

final class Controller: NSObject, ObservableObject, CLLocationManagerDelegate, CWEventDelegate {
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
            link = nil
            reset()
            locationLabel = "打开定位设置"
            status = "定位不可用，请检查系统定位服务和 WiFiProfiles 权限。"
        default:
            locationLabel = "打开定位设置"
            refresh()
            status = link == nil ? "定位已授权，请确认已连接 Wi-Fi。" : "定位已授权"
        }
    }

    @Published var link: Link?
    @Published var status = ""
    @Published var login = SMAppService.mainApp.status == .enabled
    @Published var busy = false
    @Published var enabled = (UserDefaults.standard.object(forKey: "switch") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "switch"); reset() }
    }
    @Published var fallback = (UserDefaults.standard.object(forKey: "fallback") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(fallback, forKey: "fallback"); reset() }
    }
    @Published var serviceStatus = ServiceClient.daemon.status
    func updateService() {
        serviceStatus = ServiceClient.daemon.status
    }

    func toggleService() {
        let daemon = ServiceClient.daemon
        do {
            if daemon.status == .enabled || daemon.status == .requiresApproval {
                try daemon.unregister()
            } else {
                try daemon.register()
            }
            updateService()
            if serviceStatus == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { status = error.localizedDescription; print(error); fflush(stdout) }
    }

    func checkService() {
        DispatchQueue.global().async {
            let result: String
            do { result = try ServiceClient.call() }
            catch { result = error.localizedDescription }
            DispatchQueue.main.async { self.status = result }
        }
    }

    private let writer = NetworkWriter()
    private var handled = false
    private let wifi = CWWiFiClient.shared()
    private var pending: DispatchWorkItem?
    @Published var monitorError = ""

    private func subscribe() {
        wifi.delegate = self
        monitorError = ""
        for event in [CWEventType.ssidDidChange, .linkDidChange, .powerDidChange] {
            do { try wifi.startMonitoringEvent(with: event) }
            catch { monitorError = "Wi-Fi 监听异常，请刷新重试：" + error.localizedDescription }
        }
    }

    private func changed() {
        DispatchQueue.main.async { [weak self] in self?.refresh() }
    }

    func ssidDidChangeForWiFiInterface(withName name: String) { changed() }
    func linkDidChangeForWiFiInterface(withName name: String) { changed() }
    func powerStateDidChangeForWiFiInterface(withName name: String) { changed() }
    func clientConnectionInterrupted() { reconnect() }
    func clientConnectionInvalidated() { reconnect() }

    private func reconnect() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.subscribe()
            self?.refresh()
        }
    }

    @objc private func wake(_ notification: Notification) { changed() }


    override init() {
        super.init()
        location.delegate = self
        if CommandLine.arguments.contains("--register-service") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if ![.enabled, .requiresApproval].contains(ServiceClient.daemon.status) { self.toggleService() }
                print("registration",ServiceClient.daemon.status.rawValue,self.status); fflush(stdout)
                NSLog("WiFiProfiles service status %ld", ServiceClient.daemon.status.rawValue)
            }
        }
        if CommandLine.arguments.contains("--probe-service") {
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                do {
                    for _ in 0..<2 { print("probe",try ServiceClient.call()); fflush(stdout) }
                } catch { print("probe failed",error); fflush(stdout) }
            }
        }
        if CommandLine.arguments.contains("--request-location") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.requestLocation() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake(_:)),
            name: NSWorkspace.didWakeNotification, object: nil)
        subscribe()
        refresh()
    }

    func reset() {
        handled = false
        status = ""
        schedule()
    }

    func refresh() {
        if !monitorError.isEmpty { subscribe() }
        let now = Link.read()
        if link != now {
            link = now
            handled = false
            status = ""
        }
        schedule()
    }

    private func schedule() {
        pending?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.match() }
        pending = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: task)
    }

    private func match() {
        let now = Link.read()
        guard now == link else { refresh(); return }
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
            do {
                let result: String
                switch ServiceClient.daemon.status {
                case .enabled: result = try ServiceClient.call(profile, link: target)
                case .requiresApproval: throw Failure("请先批准后台服务")
                default: result = try writer.apply(profile, to: target)
                }
                message = result + " · " + target.name
            }
            catch { message = error.localizedDescription }
            DispatchQueue.main.async { [self] in
                busy = false
                if link == target { status = message }
                if CommandLine.arguments.contains("--probe-service") { print("apply", message); fflush(stdout) }
                if !handled { schedule() }
            }
        }
    }

    func setLogin(_ on: Bool) {
        let app = SMAppService.mainApp
        do {
            if on { try app.register() } else { try app.unregister() }
            status = app.status == .requiresApproval ? "请在系统设置的登录项中允许启动" : ""
        } catch { status = error.localizedDescription; print(error); fflush(stdout) }
        login = app.status == .enabled
    }
}

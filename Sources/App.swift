import SwiftUI
import ServiceManagement
import CoreWLAN
import CoreLocation

@main
struct WiFiProfiles: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true
    private static let menuIcon: NSImage = {
        let icon = NSImage(size: NSSize(width: 24, height: 18), flipped: false) { _ in
            let wifi = NSImage(systemSymbolName: "wifi", accessibilityDescription: nil)
            let gear = NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: nil)
            wifi?.draw(in: NSRect(x: 0, y: 2, width: 21, height: 16))

            // Leave a transparent gap around the gear on both light and dark menu bars.
            let badge = NSRect(x: 13, y: 0, width: 11, height: 11)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(ovalIn: badge.insetBy(dx: -0.5, dy: -0.5)).addClip()
            NSGraphicsContext.current?.cgContext.clear(badge.insetBy(dx: -1, dy: -1))
            NSGraphicsContext.restoreGraphicsState()
            gear?.draw(in: badge)
            return true
        }
        icon.isTemplate = true
        return icon
    }()

    var body: some Scene {
        Settings {
            Editor(control: delegate.control)
        }

        MenuBarExtra(isInserted: $showMenuBarIcon) {
            Editor(control: delegate.control)
        } label: {
            Image(nsImage: Self.menuIcon)
                .accessibilityLabel("WiFiProfiles")
        }.menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // Controller reads preferences during initialization and immediately checks the network.
    let control: Controller = {
        if Bundle.main.bundleIdentifier == PreferencesMigration.currentDomain {
            PreferencesMigration.run(defaults: .standard, destination: PreferencesMigration.currentDomain)
        }
        return Controller()
    }()
    private var panel: NSWindow?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: Editor(control: control)))
            window.title = "WiFiProfiles"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            panel = window
        } else {
            control.updateService()
            control.refresh()
        }
        sender.activate(ignoringOtherApps: true)
        panel?.makeKeyAndOrderFront(nil)
        return false
    }
}

struct Editor: View {
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon = true
    @AppStorage("profiles") private var data = Data()
    private var draft = State(initialValue: Profile())
    private var blocked = State(initialValue: false)
    @ObservedObject var control: Controller

    private var profiles: [String: Profile] {
        (try? JSONDecoder().decode([String: Profile].self, from: data)) ?? [:]
    }

    private func refresh() {
        control.refresh()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("WiFiProfiles").font(.headline)
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
            }
            HStack {
                Text(control.link?.name ?? "未读取到 Wi-Fi 名称").lineLimit(1)
                Spacer()
                Button("刷新") { control.reset(); refresh() }
                if let current = control.link?.name {
                    Button("载入") { draft.wrappedValue = profiles[current] ?? Profile(ssid: current) }
                } else {
                    Button(control.locationLabel) { control.requestLocation() }
                }
            }
            Divider()
            Menu("已保存的配置（\(profiles.count)）") {
                ForEach(profiles.keys.sorted(), id: \.self) { name in
                    Button(name) { draft.wrappedValue = profiles[name]! }
                }
            }
            Form {
                TextField("Wi-Fi 名称", text: draft.projectedValue.ssid)
                Picker("IPv4", selection: draft.projectedValue.automatic) {
                    Text("DHCP").tag(true)
                    Text("手动").tag(false)
                }.pickerStyle(.segmented)
                if !draft.wrappedValue.automatic {
                    TextField("IP 地址", text: draft.projectedValue.ip)
                    TextField("子网掩码", text: draft.projectedValue.mask)
                    TextField("路由器", text: draft.projectedValue.router)
                    AddressRow(profile: draft.projectedValue, link: control.link, blocked: blocked.projectedValue)
                }
                TextField("DNS", text: draft.projectedValue.dns, prompt: Text("留空自动，多个 IPv4 用英文逗号分隔"))
            }
            if !draft.wrappedValue.ssid.isEmpty && !draft.wrappedValue.valid {
                Text("请检查 DNS、连续子网掩码和同一子网内的主机及路由器地址。").font(.caption)
            }
            HStack {
                Button("新建") { draft.wrappedValue = Profile() }
                Button("删除") {
                    var items = profiles
                    items[draft.wrappedValue.ssid] = nil
                    if let encoded = try? JSONEncoder().encode(items) {
                        data = encoded
                        control.reset()
                        draft.wrappedValue = Profile()
                    }
                }.disabled(profiles[draft.wrappedValue.ssid] == nil)
                Spacer()
                Button(profiles[draft.wrappedValue.ssid] == nil ? "保存配置" : "更新配置") {
                    var items = profiles
                    items[draft.wrappedValue.ssid] = draft.wrappedValue
                    if let encoded = try? JSONEncoder().encode(items) { data = encoded
                        control.reset() }
                }.disabled(blocked.wrappedValue || !draft.wrappedValue.valid).buttonStyle(.borderedProminent)
            }
            Divider()
            HStack {
                Toggle("自动切换", isOn: $control.enabled)
                Toggle("登录时启动", isOn: Binding(get: { control.login }, set: control.setLogin))
                Spacer()
                Button("立即应用") { control.apply(draft.wrappedValue, source: .manual) }
                    .disabled(blocked.wrappedValue || !draft.wrappedValue.valid || draft.wrappedValue.ssid != control.link?.name)
            }
            HStack {
                Toggle("显示菜单栏图标", isOn: $showMenuBarIcon)
                Text("隐藏后，重新打开应用即可配置或退出。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if control.enabled {
                Toggle("未知 Wi-Fi 恢复 DHCP 和自动 DNS", isOn: $control.fallback)
            }
            HStack {
                switch control.serviceStatus {
                case .enabled:
                    Text("免重复授权 · 已启用")
                    Spacer()
                    Button("测试连接") { control.checkService() }
                    Button("卸载服务") { control.toggleService() }
                case .requiresApproval:
                    Text("后台服务待批准")
                    Spacer()
                    Button("打开登录项") { SMAppService.openSystemSettingsLoginItems() }
                    Button("取消注册") { control.toggleService() }
                default:
                    Text("按次授权")
                    Spacer()
                    Button("启用免重复授权") { control.toggleService() }
                }
            }
            if !control.monitorError.isEmpty { Text(control.monitorError).font(.caption).foregroundStyle(.orange) }
            Text(control.status.isEmpty ? "立即应用使用当前表单，自动切换使用已保存的配置。" : control.status)
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.disabled(control.busy).padding(20).frame(width: 460).onAppear { control.updateService(); refresh() }
    }
}

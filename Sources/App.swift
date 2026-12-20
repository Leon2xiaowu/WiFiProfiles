import SwiftUI
import CoreWLAN
import CoreLocation

struct Profile: Codable {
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
        return !ssid.trimmingCharacters(in: .whitespaces).isEmpty &&
            (automatic || [ip, mask, router].allSatisfy(ipv4)) &&
            (dns.isEmpty || dns.components(separatedBy: ",").allSatisfy {
                ipv4($0.trimmingCharacters(in: .whitespaces))
            })
    }
}

@main
struct WiFiProfiles: App {
    var body: some Scene {
        MenuBarExtra {
            Editor()
        } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 17, weight: .medium))
                .imageScale(.large)
                .accessibilityLabel("WiFiProfiles")
        }.menuBarExtraStyle(.window)
    }
}

struct Editor: View {
    @AppStorage("profiles") private var data = Data()
    private var draft = State(initialValue: Profile())
    private var current = State<String?>(initialValue: nil)
    private let location = CLLocationManager()

    private var profiles: [String: Profile] {
        (try? JSONDecoder().decode([String: Profile].self, from: data)) ?? [:]
    }

    private func refresh() {
        current.wrappedValue = CWWiFiClient.shared().interface()?.ssid()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("WiFiProfiles").font(.headline)
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
            }
            HStack {
                Text(current.wrappedValue ?? "未读取到 Wi-Fi 名称").lineLimit(1)
                Spacer()
                Button("刷新") { refresh() }
                if let current = current.wrappedValue {
                    Button("载入") { draft.wrappedValue = profiles[current] ?? Profile(ssid: current) }
                } else {
                    Button("请求定位权限") { location.requestWhenInUseAuthorization() }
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
                }
                TextField("DNS", text: draft.projectedValue.dns, prompt: Text("留空自动，多个 IPv4 用英文逗号分隔"))
            }
            HStack {
                Button("新建") { draft.wrappedValue = Profile() }
                Button("删除") {
                    var items = profiles
                    items[draft.wrappedValue.ssid] = nil
                    if let encoded = try? JSONEncoder().encode(items) {
                        data = encoded
                        draft.wrappedValue = Profile()
                    }
                }.disabled(profiles[draft.wrappedValue.ssid] == nil)
                Spacer()
                Button(profiles[draft.wrappedValue.ssid] == nil ? "保存配置" : "更新配置") {
                    var items = profiles
                    items[draft.wrappedValue.ssid] = draft.wrappedValue
                    if let encoded = try? JSONEncoder().encode(items) { data = encoded }
                }.disabled(!draft.wrappedValue.valid).buttonStyle(.borderedProminent)
            }
            Text("配置仅保存在本机，暂不会修改系统网络设置。").font(.caption).foregroundStyle(.secondary)
        }.padding(20).frame(width: 460).onAppear { refresh() }
    }
}

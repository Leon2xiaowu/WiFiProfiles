import SwiftUI

struct AddressRow: View {
    @Binding var profile: Profile
    let link: Link?
    @Binding var blocked: Bool
    private var message = State(initialValue: "")
    private var conflict = State(initialValue: false)
    private var attempt = State(initialValue: 0)
    private var requested = State<Profile?>(initialValue: nil)
    private var searching = State(initialValue: false)

    private struct Input: Equatable {
        let profile: Profile
        let link: Link?
        let attempt: Int
    }

    var body: some View {
        let input = Input(profile: profile, link: link, attempt: attempt.wrappedValue)
        HStack {
            Text(message.wrappedValue).font(.caption)
                .foregroundStyle(conflict.wrappedValue ? Color.orange : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if searching.wrappedValue {
                ProgressView().controlSize(.small)
            } else if conflict.wrappedValue {
                Button("查找并填入") { requested.wrappedValue = profile; attempt.wrappedValue += 1 }
            } else {
                Button("重新检测") { attempt.wrappedValue -= 1 }
                    .disabled(link?.name != profile.ssid || !profile.valid)
            }
        }
        .task(id: input) { await inspect(input) }
        .onDisappear { blocked = false }
    }

    @MainActor private func inspect(_ input: Input) async {
        let p = input.profile
        let search = requested.wrappedValue == p
        requested.wrappedValue = nil
        searching.wrappedValue = false
        conflict.wrappedValue = false
        blocked = false
        guard let target = input.link, target.name == p.ssid else {
            message.wrappedValue = "连接此 Wi-Fi 后可检测地址"
            return
        }
        guard p.valid else { message.wrappedValue = "请先填写有效配置"; return }
        blocked = true
        searching.wrappedValue = true
        message.wrappedValue = "正在检测地址…"
        defer { if !Task.isCancelled { blocked = conflict.wrappedValue; searching.wrappedValue = false } }
        do {
            try await Task.sleep(nanoseconds: 650_000_000)
            let network = try AddressCheck.live(target)
            let result = try await Task.detached { try network.check(p.ip) }.value
            try Task.checkCancellation()
            guard try AddressCheck.live(target) == network else { throw Failure("网络已变化，请重试") }
            switch result {
            case .current: message.wrappedValue = "当前 Wi-Fi 正在使用此地址"
            case .tentative: message.wrappedValue = "未发现冲突，请确认不在 DHCP 分配池内"
            case .occupied:
                conflict.wrappedValue = true
                message.wrappedValue = "此地址可能已被占用"
                guard search else { return }
                let options = network.candidates(p)
                guard !options.isEmpty else { throw Failure("请核对子网掩码及网关，无候选地址") }
                for ip in options {
                    try Task.checkCancellation()
                    guard try AddressCheck.live(target) == network else { throw Failure("网络已变化，请重试") }
                    message.wrappedValue = "正在尝试 \(ip)…"
                    let answer = try await Task.detached { try network.check(ip) }.value
                    try Task.checkCancellation()
                    guard answer == .tentative else { continue }
                    guard profile == p, try AddressCheck.live(target) == network else { throw Failure("配置已变化，请重试") }
                    conflict.wrappedValue = false
                    profile.ip = ip
                    return
                }
                message.wrappedValue = "附近候选均有冲突，请更换地址"
            }
        } catch {
            if !Task.isCancelled { message.wrappedValue = error.localizedDescription }
        }
    }
}

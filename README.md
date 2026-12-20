# WiFiProfiles

macOS 13+ 原生菜单栏工具，无第三方依赖。用 Xcode 打开 Package.swift 编辑。安装 Command Line Tools 后构建并启动应用。

```sh
./build.sh
open dist/WiFiProfiles.app
```

从菜单栏滑杆图标打开，授权定位后刷新，载入当前 Wi-Fi。手动 IPv4 要求网关在同一子网。DNS 使用英文逗号分隔的 IPv4 地址，留空清除手动 DNS。立即应用会写入当前表单，不保存。保存以 SSID 为键，同名覆盖。

自动切换默认开启，手动关闭后会保留选择。监听 CoreWLAN 的 SSID、连接和电源变化，唤醒时也会检查。开启后合并 0.6 秒内的连续事件，网络名称及接口稳定后应用保存的配置。保存、删除、刷新会重新匹配。未知网络默认恢复 DHCP 及自动 DNS，取消勾选后保留当前设置。无法读取 SSID 时跳过。相同名称的网络共用配置，请留意同名热点。

系统可能提示管理员授权。写入影响当前网络位置的 Wi-Fi 服务，退出或关闭自动切换不会撤销设置。应用失败会尝试恢复提交前的设置，系统接受配置不代表能够联网。断网时可载入当前网络，选择 DHCP、清空 DNS 并立即应用，或通过系统设置手动恢复。

登录启动使用 SMAppService，建议固定应用路径，按系统提示在登录项中批准。重新签名、更换证书或移动应用后可能需要重新批准。

## 离线检查

```sh
mkdir -p .build
swiftc Sources/Profile.swift Sources/Network.swift Tests/Checks.swift -o .build/check
.build/check
```

## 本机签名及免重复授权

构建脚本要求当前用户钥匙串中有唯一的 WiFiProfiles Local Signing 代码签名身份。构建时将本机用户和证书指纹写入生成文件。私钥留在钥匙串。请勿将该签名身份用于其他项目或给不受信任的代码签名。

点击「启用免重复授权」，在系统设置的登录项与扩展中允许 WiFiProfiles 的 NetworkService。返回面板点击「测试连接」。这只检查通信和服务身份，不写网络配置。自动切换和登录启动独立控制。使用「卸载服务」注销服务，再移动或删除应用。

系统通过 SMAppService 管理按需启动的 root 服务。双方校验签名证书及标识，服务限定构建账户和当前控制台用户。GUI 负责读取 SSID，后台服务无法读取 SSID 时依赖 GUI 的匹配结果。请保护本地账户、偏好设置和签名钥匙串。服务允许客户端提交手动配置，不限于已保存的配置。使用前确认同名热点风险。

开发检查可使用 --probe-service 启动参数进行两次只读连接测试。运行测试时应关闭自动切换，避免正常的启动匹配写入网络。

## 手动 IPv4 检测

在当前 Wi-Fi 的手动表单中填写有效配置，停止输入约 0.65 秒后，应用使用系统 ping 和 ARP 记录检查该地址。检测到冲突时暂停表单保存和立即应用。点击「查找并填入」会在同一子网尝试最多三个候选，跳过网络地址、广播地址、本机、网关及配置中的 DNS。只回填表单，不保存或应用。开启自动切换时，随后保存会触发重新匹配。

检测范围仅限当前连接的子网，不检查后台切换时的已保存配置。离线设备、客户端隔离和 DHCP 租约可能导致漏判，缓存也可能导致误判。建议在路由器上保留静态地址。检测失败时可自行核实后手动配置。

运行离线测试（不发送探测）。

```sh
swiftc Sources/Network.swift Sources/Profile.swift Sources/AddressCheck.swift Tests/Addresses.swift -o .build/addresses
.build/addresses
```

## 查看日志

打开 macOS「控制台」（Console），在左侧选择本机，点击「开始」后重新打开 WiFiProfiles 或复现问题。在搜索框输入 `local.leon.WiFiProfiles`，将搜索条件设为「子系统」，即可同时查看主应用和后台网络服务的日志。

按类别可进一步筛选应用启动和权限（App）、连接和监听（WiFi）、配置匹配和应用（Profile）、后台服务（Service）。日志不直接记录 Wi-Fi 名称、IP 或 DNS 地址，动态错误详情可能显示为 `<private>`。

也可以在终端实时查看：

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "local.leon.WiFiProfiles"'
```

## 配置成功通知

首次成功写入并应用 Wi-Fi 配置时，WiFiProfiles.app 会请求通知权限。允许后，自动切换和手动应用成功时都会显示通知，说明当前 IPv4 模式。通知不显示网络名称或地址。配置已匹配、应用失败或回滚时不会通知。可在「系统设置 → 通知 → WiFiProfiles」中更改权限。

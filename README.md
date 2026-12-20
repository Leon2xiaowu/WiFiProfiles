# WiFiProfiles

macOS 13+ 原生菜单栏工具，无第三方依赖。用 Xcode 打开 Package.swift 编辑。安装 Command Line Tools 后构建并启动应用。

```sh
./build.sh
open dist/WiFiProfiles.app
```

从菜单栏滑杆图标打开，授权定位后刷新，载入当前 Wi-Fi。手动 IPv4 要求网关在同一子网。DNS 使用英文逗号分隔的 IPv4 地址，留空清除手动 DNS。立即应用会写入当前表单，不保存。保存以 SSID 为键，同名覆盖。

自动切换默认关闭。监听 CoreWLAN 的 SSID、连接和电源变化，唤醒时也会检查。开启后合并 0.6 秒内的连续事件，网络名称及接口稳定后应用保存的配置。保存、删除、刷新会重新匹配。未知网络默认保留当前设置，可勾选恢复 DHCP 及自动 DNS。无法读取 SSID 时跳过。相同名称的网络共用配置，请留意同名热点。

系统可能提示管理员授权。写入影响当前网络位置的 Wi-Fi 服务，退出或关闭自动切换不会撤销设置。应用失败会尝试恢复提交前的设置，系统接受配置不代表能够联网。断网时可载入当前网络，选择 DHCP、清空 DNS 并立即应用，或通过系统设置手动恢复。

登录启动使用 SMAppService，建议固定应用路径，按系统提示在登录项中批准。本地临时签名重建后可能需要重新授权。

## 离线检查

```sh
mkdir -p .build
swiftc Sources/Profile.swift Sources/Network.swift Tests/Checks.swift -o .build/check
.build/check
```

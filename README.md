# WiFiProfiles

macOS 13+ 原生菜单栏工具。使用 SwiftUI、AppKit、Core WLAN 和 Core Location，无第三方依赖。

安装 Xcode 或 Command Line Tools 后，在项目根目录运行

```sh
./build.sh
open .build/WiFiProfiles.app
```

点击菜单栏的 Wi-Fi 图标。首次读取网络名称时请求定位权限，授权后点击刷新和载入。也可以手动输入网络名称。配置以 SSID 为键保存在 UserDefaults，同名配置会更新。DNS 目前只支持 IPv4。

可用 Xcode 打开 Package.swift 编辑代码。请使用上述脚本生成带定位用途说明和本地签名的应用。

## 后续开发

- 使用 SystemConfiguration 实现授权写入、验证和失败回滚。
- 监听 Wi-Fi 切换，区分未知网络与无法读取 SSID 的情况。
- 添加自动切换开关、默认 DHCP 配置和登录启动。

当前版本仅编辑本地配置。

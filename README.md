# WiFiProfiles

**简体中文** · [English](README.en.md)

WiFiProfiles 是一款原生 macOS 菜单栏工具，按 Wi-Fi 名称（SSID）自动切换 IPv4 和 DNS 设置。例如，在办公室使用固定 IP 和内部 DNS，回家后自动切回 DHCP。无需第三方依赖。

- 连接 Wi-Fi、切换网络或从睡眠唤醒后，自动匹配已保存的配置。
- 手动填写 IPv4 时检查地址冲突，也可查找候选地址。
- 支持登录启动、配置成功通知和可选的后台服务。

## 从 DMG 安装（仅 Apple Silicon）

适用于搭载 Apple Silicon 的 Mac，要求 macOS 13 或更高版本。**安装包里的应用已签名，无需自行签名或安装证书。**

从 1.0 升级时，先在旧版点「卸载服务」（如已启用），关闭「登录时启动」并退出。替换应用后，首次启动会自动复制旧版保存的 Wi-Fi 配置、自动切换、未知网络回退和菜单栏图标设置。旧数据保留。请重新允许定位和通知，按需重新开启登录启动和后台服务。

1. 双击打开 `WiFiProfiles.dmg`，将 WiFiProfiles 拖到「应用程序」。
2. 推出磁盘映像。打开应用前，请先阅读下方的网络设置提醒。

## 首次启动

> **先记录当前 IP、子网掩码、路由器和 DNS。** 自动切换和「未知 Wi-Fi 恢复 DHCP 和自动 DNS」默认开启。首次读取到的网络可能尚无配置，应用可能立刻覆盖现有手动设置。若当前网络依赖固定 IP，请先断开 Wi-Fi，打开应用并关闭「自动切换」，再重新连接并配置。

从「应用程序」打开 WiFiProfiles。应用使用自签名，未经 Apple 公证。如果 macOS 阻止打开，请先核实来源和校验值，再到「系统设置 → 隐私与安全性」查看是否提供「仍要打开」选项。

1. 点击菜单栏的 Wi-Fi 齿轮图标，允许定位以读取 SSID，点击「刷新」和「载入」。读不到 SSID 时会跳过自动切换。
2. 选择 DHCP 或「手动」。手动模式下填写 IPv4、子网掩码和同一子网的路由器地址。DNS 用英文逗号分隔多个 IPv4 地址，留空恢复自动 DNS。
3. 点击「保存配置」。同名 SSID 共用一份配置，「更新配置」会覆盖旧值。「立即应用」只写入当前表单，不保存。
4. 确认未知网络的处理方式，再开启「自动切换」。关闭未知网络回退会保留上一次的设置。自动切换开启时，保存、删除或刷新都可能触发重新匹配。

取消勾选「显示菜单栏图标」后，应用会记住设置并在后台运行。从「应用程序」再次打开 WiFiProfiles 即可显示配置面板。关闭面板后应用继续运行，点击「退出」可停止应用。

## 后台服务与卸载

默认按次请求管理员授权。要减少重复授权，点击「启用免重复授权」，按系统提示在「系统设置」的登录项中批准 NetworkService，再回到面板点击「测试连接」。此按钮只检查通信和身份，不写入网络设置。「登录时启动」单独控制。

后台服务由 SMAppService 按需以 root 身份启动，只接受当前控制台用户发出的已验证请求。服务可应用未保存的表单，在无法独立读取 SSID 时依赖主应用的匹配结果。请保护本地账户和钥匙串。

移动或删除应用前，先关闭登录启动，点击「卸载服务」（待批准时为「取消注册」），然后退出应用。移动、重新签名或更换证书后可能需要重新批准。

## 常见问题

- **断网后如何恢复？** 退出或关闭自动切换不会撤销已写入当前网络位置的 Wi-Fi 设置。先关闭自动切换，再载入当前网络，选择 DHCP、清空 DNS 并「立即应用」。如网络要求固定 IP，请在系统设置中恢复之前记录的参数。写入失败时应用会尝试回滚，写入成功也不保证能联网。
- **候选地址一定可用吗？** 手动表单使用 ping 和 ARP 检查当前子网，检测到冲突会阻止保存和立即应用。「查找并填入」最多尝试三个候选，只回填表单。自动切换不复查地址。离线设备、客户端隔离、缓存和 DHCP 租约都可能影响结果，建议在路由器上预留地址。
- **如何排查？** 首次成功写入后会请求通知权限。通知显示 Wi-Fi 名称、配置来源及 IPv4 和 DNS 模式，不显示具体地址。锁屏预览也可能显示 Wi-Fi 名称。可在「控制台」按下方子系统筛选，或运行以下命令查看实时日志。

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "com.leon.WiFiProfiles"' --level info
```

## 从源码构建（仅限开发者）

只有打包用的 Mac 需要配置签名身份。脚本会生成 `dist/WiFiProfiles.dmg` 并输出 SHA-256 校验值。

需要 macOS 13 或更高版本和 Swift 5.9 或更高版本。用日常登录账户在源码根目录操作。若尚未安装命令行工具，运行 `xcode-select --install`，完成系统安装向导后用 `swiftc --version` 检查版本。

### 1. 创建本机代码签名身份

构建脚本仅嵌入证书指纹，供主应用和服务相互验证。私钥保留在构建机，不要使用 sudo 构建。

1. 用 Spotlight 打开「钥匙串访问」，选择「登录」钥匙串。如果「我的证书」中已有下方同名证书且展开可见私钥，直接跳到验证。
2. 在菜单栏选择「钥匙串访问」→「证书助理」→「创建证书」。可参考 [Apple 自签名证书指南](https://support.apple.com/zh-cn/guide/keychain-access/kyca8916/mac)。
3. 名称准确填写 `WiFiProfiles Local Signing`，身份类型选「自签名根证书」（Self Signed Root），证书类型选「代码签名」（Code Signing）。完成创建，保存在登录钥匙串中。
4. 在终端验证，以下命令应只输出一行匹配的身份。

```sh
security find-identity -p codesigning | grep -F '"WiFiProfiles Local Signing"'
```

没有输出时，请检查名称、登录钥匙串是否已解锁，以及证书是否有配对私钥。多行表示有重名身份，请先在钥匙串中核对，避免误删仍在使用的证书。不要导出、上传或共享私钥，也不要用此身份为其他项目签名。

### 2. 构建并验证

```sh
./build.sh
codesign --verify --deep --strict --verbose=2 dist/WiFiProfiles.app
```

如钥匙串提示 `codesign` 使用私钥，确认是本次构建后允许。脚本会打包并验证应用。仅用 Xcode 打开 `Package.swift` 可编辑源码，完整安装请使用脚本。若签名失败，先检查证书有效期和私钥访问权限，保留错误信息排查。

## 开发与离线测试

以下测试不发送网络探测。调试后台服务时，先关闭自动切换并退出应用，再给主程序传入 `--probe-service`，执行两次只读连接测试。

```sh
mkdir -p .build
swiftc Sources/Profile.swift Sources/Network.swift Tests/Checks.swift -o .build/check
.build/check
swiftc Sources/Network.swift Sources/Profile.swift Sources/AddressCheck.swift Tests/Addresses.swift -o .build/addresses
.build/addresses
```

## 许可证

[GNU GPL v3](LICENSE)

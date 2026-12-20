# WiFiProfiles

[简体中文](README.md) · **English**

WiFiProfiles is a native macOS menu bar app that switches IPv4 and DNS settings by Wi-Fi network name (SSID). Use a static address and internal DNS at work, then switch back to DHCP at home. No third-party dependencies.

- Match saved profiles when joining a network, switching Wi-Fi or waking from sleep.
- Check for IPv4 conflicts while editing a manual address and look for alternatives.
- Optionally launch at login, receive success notifications and enable a background service.

**Building from source requires local code signing on your Mac.** Use the [AI installation prompt](#ai-installation-prompt) or follow the steps below. The app interface is in Chinese, so this guide includes the labels you’ll see.

## Install from source

Use macOS 13 or later and Swift 5.9 or later. Work from the source directory under your regular login account. If needed, run `xcode-select --install`, complete the installer and check `swiftc --version`.

### 1. Create a local signing identity

The build script signs the app and its helper with the same identity. It writes the certificate fingerprint, username and UID to the locally generated `.build/Identity.swift`. The two processes verify each other’s signatures. Build under the account that will run the app. **Do not run `sudo ./build.sh` or distribute the resulting bundle to other users.**

1. Open Keychain Access using Spotlight and select the login keychain. If My Certificates already contains the identity below with a private key underneath it, skip to verification.
2. Choose **Keychain Access → Certificate Assistant → Create a Certificate**. See [Apple’s guide to self-signed certificates](https://support.apple.com/guide/keychain-access/kyca8916/mac).
3. Enter exactly `WiFiProfiles Local Signing` as the name. Set Identity Type to **Self Signed Root** and Certificate Type to **Code Signing**. Finish creating the certificate in the login keychain.
4. Verify the identity in Terminal. Expect exactly one matching line.

```sh
security find-identity -p codesigning | grep -F '"WiFiProfiles Local Signing"'
```

If nothing appears, check the spelling, unlock the login keychain and verify that the certificate has a matching private key. If multiple lines appear, inspect the duplicates before proceeding to avoid deleting an identity still in use. Keep the private key on your Mac and reserve this identity for WiFiProfiles.

### 2. Build and verify

```sh
./build.sh
codesign --verify --deep --strict --verbose=2 dist/WiFiProfiles.app
```

If Keychain Access asks to let `codesign` use your key, confirm the request belongs to this build before allowing it. You can edit the project by opening `Package.swift` in Xcode. Use the script to package and sign the complete app. If signing fails, check the certificate expiration date and private key permissions, and keep the error output for diagnosis.

### 3. First launch

> **Record your current IP address, subnet mask, router and DNS first.** Automatic switching and the fallback to DHCP and automatic DNS on unknown networks are both enabled by default. The first network may have no saved profile, so the app could replace your manual settings immediately. If you rely on a static IP, disconnect Wi-Fi before opening the app, turn off automatic switching (自动切换), then reconnect and configure your profile.

Copy `dist/WiFiProfiles.app` to a stable location such as `~/Applications` and open that copy. Keep using the same copy afterward.

1. Click the Wi-Fi and gear menu bar icon. Allow Location access to read the SSID, then click Refresh (刷新) and Load (载入). Automatic switching skips networks whose SSID cannot be read.
2. Choose DHCP or Manual (手动). For manual addressing, enter an IPv4 address, subnet mask and router on the same subnet. Separate DNS server IPv4 addresses with commas. Leave DNS blank for automatic DNS.
3. Click Save Profile (保存配置). Networks with identical SSIDs share a profile. Update Profile (更新配置) overwrites it. Apply Now (立即应用) writes the form without saving it.
4. Review the unknown-network fallback (未知 Wi-Fi 恢复 DHCP 和自动 DNS) before enabling automatic switching. Disabling fallback preserves the previous settings on unknown networks. Saving, deleting or refreshing can trigger matching again while automatic switching is on.

## AI installation prompt

Open the source folder in an AI coding assistant with local terminal access on your Mac. Paste the entire prompt below. Handle passwords, Keychain dialogs and system approvals yourself.

```text
Install WiFiProfiles from the current source folder on this Mac. Read README.en.md, build.sh and Helper/Daemon.plist first. Check macOS, Swift, Command Line Tools, my regular login account and any existing installation. If tools are missing, start the official installer and wait for me to finish.
Check for exactly one code signing identity named WiFiProfiles Local Signing in my login keychain. Reuse it if present. If missing, guide me through creating a Self Signed Root certificate of type Code Signing in Keychain Access, then check again. Stop and explain duplicate or invalid identities. Never request passwords, export keys, delete certificates, weaken security settings or bypass signing.
Run both offline tests from the README, ./build.sh and strict codesign verification. Do not build with sudo. Diagnose failures using the actual errors without changing source or skipping verification. Install the verified app in ~/Applications. Ask before handling an existing app or registered service to avoid overwriting it.
Before launch, remind me to record my network settings and explain the default DHCP and automatic DNS fallback for unknown networks. Wait for me to confirm readiness before opening the app. Guide me through Location access, refreshing and loading my SSID. Only apply settings, enable the helper or enable launch at login with my explicit consent. If I choose the helper, guide me through approval and Test Connection. Pause for manual steps and resume afterward. Report the installed path, test and signature results, permission status, outstanding steps and network recovery instructions. Mark unverified steps clearly.
```

## Background service and removal

By default, macOS may request administrator authorization for each change. To reduce repeated prompts, click 启用免重复授权, approve NetworkService under Login Items in System Settings, then click Test Connection (测试连接). This button checks communication and identity without writing network settings. Launch at Login (登录时启动) is independent.

SMAppService starts the helper as root on demand. It accepts authenticated requests from the build account when that account is the active console user. The helper can apply unsaved settings and relies on the app’s network match when it cannot read the SSID independently. Protect your account and keychain.

Before moving or deleting the app, disable launch at login, click Uninstall Service (卸载服务) or Cancel Registration (取消注册) if pending, then quit. Moving the app, signing it again or changing certificates may require fresh approval.

## Troubleshooting

- **Lost connectivity?** Quitting or disabling automatic switching leaves changes in the current network location in place. Disable automatic switching, load the current network, select DHCP, clear DNS and click Apply Now. If a static address is required, restore your recorded settings in System Settings. The app attempts rollback on write failure. A successful write does not guarantee connectivity.
- **Is a suggested address free?** The manual editor checks the current subnet using ping and ARP. Detected conflicts block saving and applying. Find and Fill (查找并填入) tries up to three candidates and only fills the form. Automatic switching skips these checks. Offline devices, client isolation, stale caches and DHCP leases can affect results. Reserve the address on your router when possible.
- **Need diagnostics?** The app requests notification permission after the first successful write. Notifications omit SSIDs and addresses. Filter Console by the subsystem below or stream logs in Terminal.

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "local.leon.WiFiProfiles"' --level info
```

## Development and offline tests

These tests send no network probes. To debug the helper, disable automatic switching and quit the app before passing `--probe-service` to the main executable for two read-only connection checks.

```sh
mkdir -p .build
swiftc Sources/Profile.swift Sources/Network.swift Tests/Checks.swift -o .build/check
.build/check
swiftc Sources/Network.swift Sources/Profile.swift Sources/AddressCheck.swift Tests/Addresses.swift -o .build/addresses
.build/addresses
```

## License

[GNU GPL v3](LICENSE)

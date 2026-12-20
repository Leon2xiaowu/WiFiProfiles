#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p dist .build
tmp=$(mktemp -d .build/package.XXXXXX)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/image/WiFiProfiles.app"
mac="$app/Contents/MacOS"
daemons="$app/Contents/Library/LaunchDaemons"
mkdir -p "$mac" "$daemons" .build
id=$(security find-identity -p codesigning | awk '/"WiFiProfiles Local Signing"/ {print $2}')
[[ $id =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "需要唯一的 WiFiProfiles Local Signing 签名身份"; exit 1; }
cat > .build/Identity.swift <<SWIFT
let signer = "certificate leaf = H\"$id\""
SWIFT
service=local.leon.WiFiProfiles.network
cp Helper/Daemon.plist "$daemons/$service.plist"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp Assets/AppIcon.icns "$app/Contents/Resources/"
flags=(-O -parse-as-library -target arm64-apple-macosx13.0)
swiftc "${flags[@]}" -D DAEMON Helper/Main.swift Sources/{IPC,Profile,Network,Logging}.swift .build/Identity.swift -o "$mac/NetworkService"
swiftc "${flags[@]}" Sources/*.swift .build/Identity.swift -o "$mac/WiFiProfiles"
codesign -f -o runtime -s "$id" -i "$service" "$mac/NetworkService"
codesign -f -o runtime -s "$id" --entitlements App.entitlements "$app"
codesign --verify --strict --deep "$app"
ln -s /Applications "$tmp/image/Applications"
cp Install.txt "$tmp/image/"
hdiutil create -volname WiFiProfiles -srcfolder "$tmp/image" -format UDZO -fs HFS+ "$tmp/WiFiProfiles.dmg"
hdiutil verify "$tmp/WiFiProfiles.dmg"
ditto "$app" dist/WiFiProfiles.app
mv "$tmp/WiFiProfiles.dmg" dist/
shasum -a 256 dist/WiFiProfiles.dmg

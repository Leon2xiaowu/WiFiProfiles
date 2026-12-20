#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=dist/WiFiProfiles.app
mac="$app/Contents/MacOS"
daemons="$app/Contents/Library/LaunchDaemons"
mkdir -p "$mac" "$daemons" .build
id=$(security find-identity -p codesigning | awk '/"WiFiProfiles Local Signing"/ {print $2}')
[[ $id =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "需要唯一的 WiFiProfiles Local Signing 签名身份"; exit 1; }
cat > .build/Identity.swift <<SWIFT
let signer = "certificate leaf = H\"$id\""
let ownerUID: UInt32 = $(id -u)
let NSUserNameForOwner = "$(id -un)"
SWIFT
service=local.leon.WiFiProfiles.network
cp Helper/Daemon.plist "$daemons/$service.plist"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
cp Assets/AppIcon.icns "$app/Contents/Resources/"
swiftc -O -parse-as-library -D DAEMON Helper/Main.swift Sources/{IPC,Profile,Network,Logging}.swift .build/Identity.swift -o "$mac/NetworkService"
swiftc -O -parse-as-library Sources/*.swift .build/Identity.swift -o "$mac/WiFiProfiles"
codesign -f -o runtime -s "$id" -i "$service" "$mac/NetworkService"
codesign -f -o runtime -s "$id" --entitlements App.entitlements "$app"
codesign --verify --strict --deep "$app"

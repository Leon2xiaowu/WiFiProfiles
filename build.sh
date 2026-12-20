#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=.build/WiFiProfiles.app
mkdir -p "$app/Contents/MacOS"
swiftc -parse-as-library -O Sources/*.swift -o "$app/Contents/MacOS/WiFiProfiles"
cp Info.plist "$app/Contents/"
for key in CFBundleName CFBundleDisplayName NSLocationUsageDescription NSLocationWhenInUseUsageDescription; do
    value=$(plutil -extract "$key" raw "$app/Contents/Info.plist")
    test -n "$value" || exit 1
done
codesign --force --sign - "$app"

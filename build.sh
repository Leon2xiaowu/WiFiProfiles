#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=.build/WiFiProfiles.app
mkdir -p "$app/Contents/MacOS"
swiftc -parse-as-library -O Sources/*.swift -o "$app/Contents/MacOS/WiFiProfiles"
cp Info.plist "$app/Contents/"
codesign --force --sign - "$app"

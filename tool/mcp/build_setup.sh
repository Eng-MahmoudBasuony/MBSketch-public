#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="../../build/macos/MBSketch MCP Setup.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp mbsketch.py setup.py "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.mbsketch.mcp-setup</string>
<key>CFBundleExecutable</key><string>Setup</string>
<key>CFBundleName</key><string>MBSketch MCP Setup</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
xcrun swiftc Setup.swift -o "$app/Contents/MacOS/Setup"
codesign --force --sign - "$app"

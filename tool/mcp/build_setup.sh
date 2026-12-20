#!/bin/sh
set -eu
cd "$(dirname "$0")"
(cd ../.. && flutter test tool/mcp/export_catalog.dart --reporter expanded)
sh build_apps.sh
app="../../build/macos/MBSketch MCP Setup.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp file_manager.py reveal_export.py resource_registry.py ../../mcp_apps/dist/*.html mbsketch.py editor_transport.py tools.json setup.py codex_revision.py installer_clients.py "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.mbsketch.mcp-setup</string>
<key>CFBundleExecutable</key><string>Setup</string>
<key>CFBundleName</key><string>MBSketch MCP Setup</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>2</string>
</dict></plist>
PLIST
xcrun swiftc Setup.swift -o "$app/Contents/MacOS/Setup"
codesign --force --sign - "$app"

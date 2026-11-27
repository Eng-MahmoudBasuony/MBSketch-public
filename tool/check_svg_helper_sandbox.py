"""Exercise the bundled helper from an actually sandboxed macOS app."""
import pathlib
import plistlib
import shutil
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix='mbsketch-svg-sandbox-') as folder:
    bundle = pathlib.Path(folder) / 'Smoke.app'
    contents = bundle / 'Contents'
    resources = contents / 'Resources'
    binary = contents / 'MacOS' / 'Smoke'
    resources.mkdir(parents=True)
    binary.parent.mkdir()
    (contents / 'Info.plist').write_bytes(plistlib.dumps({
        'CFBundleIdentifier': 'com.mbsketch.vectorizer-smoke',
        'CFBundleExecutable': 'Smoke', 'CFBundlePackageType': 'APPL',
    }))
    shutil.copy2(root / 'assets/native_tools/vtracer/vtracer-macos-sandbox', resources / 'vtracer')
    shutil.copy2(sys.argv[1], resources / 'input.png')
    entitlements = pathlib.Path(folder) / 'parent.entitlements'
    entitlements.write_bytes(plistlib.dumps({'com.apple.security.app-sandbox': True}))
    subprocess.run(['xcrun', 'swiftc', str(root / 'tool/svg_helper_sandbox_smoke.swift'), '-o', str(binary)], check=True)
    subprocess.run(['codesign', '--force', '--sign', '-', '--entitlements', str(entitlements), str(bundle)], check=True)
    subprocess.run([str(binary)], check=True, timeout=60)

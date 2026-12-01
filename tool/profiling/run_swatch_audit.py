"""Isolated W2.1 full-consumer Profile measurements; no production observers."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess

from qa_source_layout import write_qa_template, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]
ADAPTER = '''
    var qaLosses = 0
    _ = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: NSApp, queue: .main) { _ in qaLosses += 1 }
    let channel = FlutterMethodChannel(name: "mbsketch.qa.swatch", binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let window = self else { result(FlutterMethodNotImplemented); return }
      if call.method == "focus" {
        guard let screen = NSScreen.screens.first(where: { $0.backingScaleFactor == 2 && $0.maximumFramesPerSecond == 120 }) else { result(FlutterError(code: "display_missing", message: "Matched display unavailable", details: nil)); return }
        window.setContentSize(NSSize(width: 1360, height: 900))
        window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 20, y: screen.visibleFrame.minY + 20))
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); result(nil); return
      }
      if call.method == "resize", let args = call.arguments as? [String: Any], let width = args["width"] as? Double {
        window.setContentSize(NSSize(width: width, height: 900)); result(nil); return
      }
      if call.method == "status" {
        result(["active": NSApp.isActive, "key": window.isKeyWindow, "foregroundLosses": qaLosses,
          "frontmost": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown",
          "screen": window.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber ?? -1,
          "dpr": window.backingScaleFactor, "refresh": window.screen?.maximumFramesPerSecond ?? -1,
          "thermal": ProcessInfo.processInfo.thermalState.rawValue]); return
      }
      result(FlutterMethodNotImplemented)
    }
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--resize', action='store_true', help='D1.1 bounded resize scenario')
    args = parser.parse_args()
    checkout, output = args.checkout.resolve(), args.output.resolve()
    snapshot_root = (ROOT / 'artifacts/refactor-swatch/snapshots').resolve()
    if (checkout == ROOT or (ROOT in checkout.parents and snapshot_root not in checkout.parents)
            or output.exists() or not (checkout / 'pubspec.yaml').is_file()):
        raise ValueError('Separate snapshot and fresh output required')
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audit)
    before = audit.owned_processes()
    original = native = None
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], check=True)
        runner = audit.RUNNER
        pubspec = runner / 'pubspec.yaml'
        window = runner / 'macos/Runner/MainFlutterWindow.swift'
        original, native = pubspec.read_text(), window.read_text()
        pubspec.write_text(original.replace(f'    path: {ROOT}\n', f'    path: {checkout}\n', 1))
        subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
        window.write_text(native.replace('    RegisterGeneratedPlugins(registry: flutterViewController)', ADAPTER + '\n    RegisterGeneratedPlugins(registry: flutterViewController)', 1))
        write_qa_template(ROOT / 'tool/profiling/swatch_consumers.dart.template', runner / 'integration_test/swatch_consumers_test.dart', checkout)
        output.parent.mkdir(parents=True, exist_ok=True)
        (runner / 'test_driver/swatch_driver.dart').write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\nFuture<void> main()=>integrationDriver(writeResponseOnFailure:true,responseDataCallback:(data)async{await File.fromUri(Uri.parse(" + json.dumps(output.as_uri()) + ")).writeAsString(jsonEncode(data));});\n")
        subprocess.run(['flutter', 'drive', '--profile', '--dart-define=SWATCH_RESIZE=' + str(args.resize).lower(), '-d', 'macos', '--driver=test_driver/swatch_driver.dart', '--target=integration_test/swatch_consumers_test.dart'], cwd=runner, check=True)
    finally:
        try:
            audit.retire(before)
        finally:
            if original is not None:
                (audit.RUNNER / 'pubspec.yaml').write_text(original)
            if native is not None:
                (audit.RUNNER / 'macos/Runner/MainFlutterWindow.swift').write_text(native)


if __name__ == '__main__':
    main()

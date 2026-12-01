"""Bounded QA-only foreground tracing. No measurement-tool corrections or RAM sampling."""
import argparse, importlib.util, json, shutil, subprocess, time
from pathlib import Path
from qa_source_layout import write_qa_template, resolve_source_file

ROOT=Path(__file__).resolve().parents[2]
ADAPTER=r'''
    var qaEvents = [[String: Any]]()
    var qaActivationRequests = 0
    let qaStamp: (String, [String: Any]) -> Void = { [weak self] event, extra in
      var item: [String: Any] = ["epochUs": Int64(Date().timeIntervalSince1970 * 1000000),
        "uptimeUs": Int64(ProcessInfo.processInfo.systemUptime * 1000000), "event": event,
        "ownerPid": ProcessInfo.processInfo.processIdentifier,
        "active": NSApp.isActive, "key": self?.isKeyWindow ?? false,
        "frontmost": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown",
        "frontmostPid": NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1,
        "screen": self?.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber ?? -1,
        "dpr": self?.backingScaleFactor ?? -1, "refreshHz": self?.screen?.maximumFramesPerSecond ?? -1,
        "width": self?.contentView?.frame.width ?? -1, "height": self?.contentView?.frame.height ?? -1]
      for (key, value) in extra { item[key] = value }
      qaEvents.append(item)
    }
    for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
      _ = NotificationCenter.default.addObserver(forName: name, object: NSApp, queue: .main) { _ in qaStamp(name.rawValue, [:]) }
    }
    for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
      _ = NotificationCenter.default.addObserver(forName: name, object: self, queue: .main) { _ in qaStamp(name.rawValue, [:]) }
    }
    for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
      _ = NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { note in
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        qaStamp(name.rawValue, ["observedBundle": app?.bundleIdentifier ?? "unknown", "observedPid": app?.processIdentifier ?? -1])
      }
    }
    let qaPoll = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in qaStamp("frontmost.poll", [:]) }
    qaStamp("native.trace.installed", [:])
    let qaChannel = FlutterMethodChannel(name: "mbsketch.qa.foreground", binaryMessenger: flutterViewController.engine.binaryMessenger)
    qaChannel.setMethodCallHandler { [weak self] call, result in
      guard let window = self else { result(FlutterMethodNotImplemented); return }
      let args = call.arguments as? [String: Any] ?? [:]
      let source = args["source"] as? String ?? "unspecified"
      if call.method == "case" { result("QA_CASE_PLACEHOLDER"); return }
      if call.method == "activateOnce" {
        guard qaActivationRequests == 0 else { result(FlutterError(code: "extra_activation", message: "Only one explicit activation allowed", details: nil)); return }
        guard let screen = NSScreen.screens.first(where: { $0.backingScaleFactor == 2 && $0.maximumFramesPerSecond == 120 }) else { result(FlutterError(code: "display_missing", message: "2x/120Hz display unavailable", details: nil)); return }
        qaActivationRequests += 1
        window.setContentSize(NSSize(width: 1360, height: 820))
        window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 20, y: screen.visibleFrame.minY + 20))
        qaStamp("QA.activation.request", ["source": source, "api": "NSWindow.makeKeyAndOrderFront + NSApp.activate(ignoringOtherApps:true)"])
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
        qaStamp("QA.activation.return", ["source": source]); result(nil); return
      }
      if call.method == "resize" {
        qaStamp("resize.before", ["source": source])
        window.setContentSize(NSSize(width: args["width"] as! Double, height: 820))
        qaStamp("resize.return", ["source": source]); result(nil); return
      }
      if call.method == "mark" { qaStamp("phase", ["source": source]); result(nil); return }
      if call.method == "finish" {
        qaStamp("trace.finish", [:]); qaPoll.invalidate()
        result(["events": qaEvents, "explicitQAActivationRequests": qaActivationRequests,
          "os": ProcessInfo.processInfo.operatingSystemVersionString,
          "bundle": Bundle.main.bundleIdentifier ?? "unknown"]); return
      }
      result(FlutterMethodNotImplemented)
    }
'''
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--case',choices=['wait','fixtures','resize'],required=True);p.add_argument('--checkout',type=Path,required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 checkout=a.checkout.resolve();out=a.output.resolve()
 if checkout==ROOT or ROOT in checkout.parents or out.exists():raise ValueError('Isolated snapshot and fresh output required')
 spec=importlib.util.spec_from_file_location('audit',ROOT/'tool/profiling/run_audit.py');audit=importlib.util.module_from_spec(spec);spec.loader.exec_module(audit)
 before=audit.owned_processes();original=None;native=None
 out.parent.mkdir(parents=True,exist_ok=True)
 try:
  subprocess.run(['python3',str(ROOT/'tool/profiling/prepare_runner.py')],check=True)
  runner=audit.RUNNER;pub=runner/'pubspec.yaml';window=runner/'macos/Runner/MainFlutterWindow.swift';original=pub.read_text();native=window.read_text()
  pub.write_text(original.replace(f'    path: {ROOT}\n',f'    path: {checkout}\n',1));subprocess.run(['flutter','pub','get'],cwd=runner,check=True)
  window.write_text(native.replace('    RegisterGeneratedPlugins(registry: flutterViewController)',ADAPTER.replace('QA_CASE_PLACEHOLDER',a.case)+'\n    RegisterGeneratedPlugins(registry: flutterViewController)',1))
  write_qa_template(ROOT/'tool/profiling/foreground_diagnostic.dart.template',runner/'integration_test/foreground_diagnostic_test.dart', checkout)
  driver=runner/'test_driver/foreground_diagnostic_driver.dart';driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\nFuture<void> main()=>integrationDriver(writeResponseOnFailure:true,responseDataCallback:(data)async{await File("+json.dumps(str(out))+").writeAsString(jsonEncode(data));});\n")
  with subprocess.Popen(['flutter','drive','-v','--profile','-d','macos','--driver=test_driver/foreground_diagnostic_driver.dart','--target=integration_test/foreground_diagnostic_test.dart','--dart-define=FOREGROUND_CASE='+a.case],cwd=runner,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1) as process:
   for line in process.stdout:print(json.dumps({'epochUs':time.time_ns()//1000,'source':'flutter.drive.stdout','line':line.rstrip()}),flush=True)
   if process.wait()!=0:raise RuntimeError('Diagnostic failed; retain separate log/partial result, no automatic retry')
 finally:
  try:audit.retire(before)
  finally:
   if original is not None:(audit.RUNNER/'pubspec.yaml').write_text(original)
   if native is not None:(audit.RUNNER/'macos/Runner/MainFlutterWindow.swift').write_text(native)
if __name__=='__main__':main()

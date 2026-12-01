"""Run a narrow timeline UI audit in a separately instrumented QA snapshot."""
import argparse
import ctypes
import re
import threading
import time
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess

from qa_source_layout import write_qa_template, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]

def instrument(checkout):
    checkout = checkout.resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Separate QA snapshot required')
    path = resolve_source_file(checkout, 'lib/features/editor/presentation/editor_window/editor_app.dart', 'lib/presentation/editor_app.dart')
    editor_relative = path.relative_to(checkout / 'lib').as_posix()
    text = path.read_text()
    if 'w11BuildCounts' in text or text.count('  Widget timeline(EditorState s) {') != 1:
        raise ValueError('Unexpected or already instrumented source')
    # Counters are QA-only and identical at the owner boundary in both versions.
    text = text.replace('class EditorWindow extends StatefulWidget {',
        "final w11BuildCounts = <String,int>{};\nvoid w11Build(String name) => w11BuildCounts.update(name,(n)=>n+1,ifAbsent:()=>1);\n\nclass EditorWindow extends StatefulWidget {",1)
    text = text.replace('  Widget timeline(EditorState s) {',
                        "  Widget timeline(EditorState s) {\n    w11Build('rangeOwner');",1)
    path.write_text(text)
    for relative, marker in [('lib/features/timeline_view/timeline_panel.dart','panel'),
                              ('lib/features/segment_preview/preview_range_dialog.dart','dialog')]:
        path = resolve_source_file(checkout, {
            'lib/features/timeline_view/timeline_panel.dart': 'lib/features/timeline_view/presentation/timeline/timeline_panel.dart',
            'lib/features/segment_preview/preview_range_dialog.dart': 'lib/features/segment_preview/presentation/preview_range/preview_range_dialog.dart',
        }[relative], relative)
        text = path.read_text()
        text = "import 'package:mbsketch/" + str(editor_relative) + "' show w11Build;\n" + text
        anchor = 'Widget build(BuildContext context)'
        idx = text.index(anchor)
        if text[idx:].startswith(anchor + ' =>'):
            text = text[:idx] + text[idx:].replace(anchor + ' =>',
                anchor + f" {{ w11Build('{marker}'); return w11Content(context); }}\n  Widget w11Content(BuildContext context) =>", 1)
        else:
            brace = text.index('{',idx)
            text = text[:brace+1] + f"\n    w11Build('{marker}');" + text[brace+1:]
        path.write_text(text)

    current_range = 'lib/features/timeline_view/presentation/timeline/widgets/timeline_range_controls.dart'
    legacy_range = 'lib/features/timeline_view/timeline_range_controls.dart'
    if (checkout / current_range).exists() or (checkout / legacy_range).exists():
        path = resolve_source_file(checkout, current_range, legacy_range)
        text = path.read_text()
        text = "import 'package:mbsketch/" + str(editor_relative) + "' show w11Build;\n" + text
        text = text.replace('  Widget build(BuildContext context) {',
                            "  Widget build(BuildContext context) {\n    w11Build('rangeWidget');",1)
        path.write_text(text)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--checkout',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--instrument',action='store_true')
    p.add_argument('--resize',action='store_true',help='Native continuous-resize QA, isolated runner only')
    p.add_argument('--external-rss',action='store_true',help='External Darwin RSS trace and end-use vmmap, resize QA only')
    a=p.parse_args(); checkout=a.checkout.resolve();output=a.output.resolve()
    if checkout==ROOT or ROOT in checkout.parents or output.exists():
        raise ValueError('Fresh separate snapshot and output required')
    if a.instrument: instrument(checkout)
    spec=importlib.util.spec_from_file_location('audit',ROOT/'tool/profiling/run_audit.py')
    audit=importlib.util.module_from_spec(spec);spec.loader.exec_module(audit)
    before=audit.owned_processes();original=None;window_original=None
    samples=[];sample_pid={};stop=threading.Event();thread=None
    if a.external_rss:
        if not a.resize: raise ValueError("External resize sampling requires --resize")
        libproc=ctypes.CDLL("/usr/lib/libproc.dylib")
        libproc.proc_pidinfo.argtypes=[ctypes.c_int,ctypes.c_int,ctypes.c_uint64,ctypes.c_void_p,ctypes.c_int]
        def sample():
            while not stop.wait(.01):
                pid=sample_pid.get("pid")
                if pid:
                    buf=ctypes.create_string_buffer(96)
                    if libproc.proc_pidinfo(pid,4,0,buf,96)==96:
                        samples.append({"epochUs":time.time_ns()//1000,"rss":ctypes.c_uint64.from_buffer(buf,8).value})
        thread=threading.Thread(target=sample,daemon=True)
    try:
        subprocess.run(['python3',str(ROOT/'tool/profiling/prepare_runner.py')],check=True)
        runner=audit.RUNNER;pub=runner/'pubspec.yaml';original=pub.read_text()
        pub.write_text(original.replace(f'    path: {ROOT}\n',f'    path: {checkout}\n',1))
        subprocess.run(['flutter','pub','get'],cwd=runner,check=True)
        if a.resize:
            window=runner/'macos/Runner/MainFlutterWindow.swift'
            window_original=window.read_text()
            adapter="""
    // QA-only event count catches a transient foreground loss between endpoints.
    var qaForegroundLosses = 0
    _ = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: NSApp, queue: .main) { _ in
      qaForegroundLosses += 1
    }
    let resizeChannel = FlutterMethodChannel(name: "mbsketch.qa.resize", binaryMessenger: flutterViewController.engine.binaryMessenger)
    resizeChannel.setMethodCallHandler { [weak self] call, result in
      guard let window = self else { result(FlutterMethodNotImplemented); return }
      if call.method == "status" {
        result(["foregroundLosses": qaForegroundLosses, "frontmost": NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown",
                "active": NSApp.isActive, "key": window.isKeyWindow,
                "visible": window.isVisible, "occlusion": window.occlusionState.rawValue,
                "thermal": ProcessInfo.processInfo.thermalState.rawValue,
                "screen": window.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber ?? -1,
                "backingScale": window.backingScaleFactor,
                "screenRefresh": window.screen?.maximumFramesPerSecond ?? -1,
                "originX": window.frame.origin.x, "originY": window.frame.origin.y]); return
      }
      if call.method == "focus" {
        guard let screen = NSScreen.screens.first(where: { $0.backingScaleFactor == 2 && $0.maximumFramesPerSecond == 120 }) else {
          result(FlutterError(code: "qa_display_missing", message: "Matched 2x/120Hz QA display unavailable", details: nil)); return
        }
        window.setContentSize(NSSize(width: 1360, height: 820))
        window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX + 20, y: screen.visibleFrame.minY + 20))
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
        result(nil); return
      }
      guard call.method == "resize", let args = call.arguments as? [String: Double] else {
        result(FlutterMethodNotImplemented); return
      }
      window.setContentSize(NSSize(width: args["width"]!, height: args["height"]!))
      result(nil)
    }
"""
            window.write_text(window_original.replace('    RegisterGeneratedPlugins(registry: flutterViewController)',adapter+'\n    RegisterGeneratedPlugins(registry: flutterViewController)',1))
        template='range_resize.dart.template' if a.resize else 'range_controls.dart.template'
        write_qa_template(ROOT/'tool/profiling'/template,runner/'integration_test/range_controls_test.dart', checkout)
        driver=runner/'test_driver/range_controls_driver.dart'
        output.parent.mkdir(parents=True,exist_ok=True)
        driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\n"
            "Future<void> main() => integrationDriver(writeResponseOnFailure:true,responseDataCallback:(data) async {\n"
            f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(jsonEncode(data));\n}});\n")
        command=['flutter','drive','--profile','-d','macos',
            '--driver=test_driver/range_controls_driver.dart','--target=integration_test/range_controls_test.dart']
        if a.external_rss:
            command.append('--dart-define=RESIZE_REGIONS=true')
            thread.start()
            with subprocess.Popen(command,cwd=runner,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1) as process:
                for line in process.stdout:
                    print(line,end='',flush=True)
                    match=re.search(r'RESIZE_PROCESS (\d+)',line)
                    if match: sample_pid['pid']=int(match[1])
                if process.wait()!=0: raise RuntimeError('Resize Profile run failed; retain log/partial response')
            stop.set();thread.join(timeout=1)
            data=json.loads(output.read_text())
            for row in data['rows']:
                if 'cycle' in row:
                    values=[x['rss'] for x in samples if row['measuredStartEpochUs']<=x['epochUs']<=row['measuredEndEpochUs']]
                    if not values: raise ValueError('External resize RSS interval has no samples')
                    row['externalSampledPeakRss']=max(values)
                    row['externalSampleCount']=len(values)
            data['externalSampling']='Darwin proc_pidinfo nominal10ms in driver thread; wall-clock-filtered native resize intervals; excludes GC/vmmap/cleanup; lower-bound peak, no exact transient/GPU attribution'
            output.write_text(json.dumps(data))
            output.with_suffix('.rss.json').write_text(json.dumps(samples))
        else:
            subprocess.run(command,cwd=runner,check=True)
    finally:
        stop.set()
        if thread is not None and thread.is_alive(): thread.join(timeout=1)
        try:
            audit.retire(before)
        finally:
            if original is not None: (audit.RUNNER/'pubspec.yaml').write_text(original)
            if window_original is not None: (audit.RUNNER/'macos/Runner/MainFlutterWindow.swift').write_text(window_original)
        # Preserve failed-attempt samples after runner restoration too.
        if a.external_rss and samples:
            output.with_suffix('.rss.json').write_text(json.dumps(samples))

if __name__=='__main__':main()

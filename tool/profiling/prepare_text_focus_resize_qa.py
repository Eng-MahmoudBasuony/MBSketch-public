"""Prepare/build QA-only file route tests and isolated Release. Never launches QA."""
import argparse,hashlib,json,pathlib,plistlib,shutil,subprocess,uuid
from prepare_combined_refactor_qa import render_historical_entrypoint
ROOT=pathlib.Path(__file__).resolve().parents[2]
FILE='lib/presentation/text_editor/text_editor_dialog.dart'
EXPECTED='2d6f90e28f67dbf0de83446268408bcfd79d8ae6f697222b0b2ccc5604c505b4'
def command(argv,cwd,log):
 with log.open('w')as f:subprocess.run(argv,cwd=cwd,stdout=f,stderr=subprocess.STDOUT,check=True)
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=pathlib.Path,required=True);p.add_argument('--source',type=pathlib.Path,required=True,help='Immutable historical QA source checkout');a=p.parse_args();out=a.output.resolve();SOURCE=a.source.resolve()
 if out.exists()or out==ROOT or ROOT in out.parents:raise ValueError('Fresh external QA location required')
 assert hashlib.sha256((SOURCE/FILE).read_bytes()).hexdigest()==EXPECTED
 # The immutable pending S1 source is independent of the accepted checkout.
 out.mkdir(parents=True)
 shutil.copyfile(ROOT/'tool/profiling/send_text_focus_resize_request.py',out/'send_text_focus_resize_request.py')
 route_id=str(uuid.uuid4())
 bundle_id='com.mbsketch.focusqa.focusResizeQa.r'+uuid.uuid4().hex[:12]
 template=(ROOT/'tool/profiling/text_focus_qa_app_delegate.swift.template').read_text().replace('__QA_ROUTE_ID__',route_id)
 # Pure request validation: no NSApplication, window, input event or activation.
 swift=template.split('@main')[0].replace('import FlutterMacOS\n','')
 swift+=r'''
var gate=FocusQAResizeGate()
func request(_ sequence:Int,_ width:Int,_ time:Int64=1_000_000)->FocusQAResizeRequest {
  FocusQAResizeRequest(sequence:sequence,width:width,epochUs:time)
}
assert(gate.consume(request(1,560),nowUs:1_000_001)==nil)
assert(gate.consume(request(1,560),nowUs:1_000_001)=="duplicate-or-out-of-order")
assert(gate.consume(request(2,1360),nowUs:1_000_001)==nil)
assert(gate.consume(request(3,700),nowUs:1_000_001)=="unsupported-width")
assert(gate.consume(request(4,560),nowUs:6_000_001)=="expired-request")
assert(gate.consume(request(5,560,2_000_000),nowUs:1_000_001)=="expired-request")
assert(gate.consume(request(6,1360),nowUs:1_000_001)==nil)
assert(gate.attempts==6)
for sequence in 7...64 { assert(gate.consume(request(sequence,560),nowUs:1_000_001)==nil) }
assert(gate.consume(request(65,560),nowUs:1_000_001)=="request-limit")
let decoded=try! JSONDecoder().decode(FocusQAResizeRequest.self,from:Data("{\"sequence\":1,\"width\":560,\"epochUs\":1000000}".utf8))
assert(decoded.width==560)
assert(!focusQAResizeMatches(requestedWidth:1360,requestedHeight:900,observedWidth:1360,observedHeight:857,active:true,key:true))
assert(focusQAResizeMatches(requestedWidth:1360,requestedHeight:600,observedWidth:1360,observedHeight:600,active:true,key:true))
assert(focusQAResizeMatches(requestedWidth:560,requestedHeight:600,observedWidth:560,observedHeight:600,active:true,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:600,observedWidth:560,observedHeight:599,active:true,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:600,observedWidth:559,observedHeight:600,active:true,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:0,observedWidth:560,observedHeight:0,active:true,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:Double.nan,observedWidth:560,observedHeight:600,active:true,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:600,observedWidth:560,observedHeight:600,active:false,key:true))
assert(!focusQAResizeMatches(requestedWidth:560,requestedHeight:600,observedWidth:560,observedHeight:600,active:true,key:false))
assert(focusQAObservedKey(48))
assert(focusQAObservedKey(36))
assert(focusQAObservedKey(49))
for key in UInt16(0)...UInt16(255) { assert(focusQAObservedKey(key) == [48,36,49].contains(key)) }
print("Pure QA request/strict preserved-height assertions passed; no windows/events posted")
'''
 forbidden=['addGlobalMonitor','keyEvent(','makeFirstResponder(','.activate(','makeKeyAndOrderFront(','requestFocus(','super.applicationDidFinishLaunching','super.applicationWillTerminate']
 assert not any(token in template for token in forbidden)
 assert template.count('NSEvent.addLocalMonitorForEvents(matching: .keyDown)') == 1
 monitor=template.split('keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown)',1)[1].split('pollTimer =',1)[0]
 assert 'return event' in monitor and 'return nil' not in monitor
 assert 'focusQAObservedKey(event.keyCode)' in monitor
 assert not any(token in monitor for token in ['characters', 'firstResponder', 'selection', 'post(', 'sendEvent('])
 assert 'NSEvent.removeMonitor(monitor)' in template and 'keyboardMonitor = nil' in template
 (out/'route-test.swift').write_text(swift)
 command(['swiftc',str(out/'route-test.swift'),'-o',str(out/'route-test')],ROOT,out/'route-compile.log')
 command([str(out/'route-test')],ROOT,out/'route-test.log')
 run=out/'runner'
 command(['flutter','create','--platforms=macos','--project-name=focus_resize_qa','--org=com.mbsketch.focusqa',str(run)],ROOT,out/'create.log')
 text=(SOURCE/'pubspec.yaml').read_text();start=text.index('\nflutter:\n');end=text.index('\ndependency_overrides:')
 overrides=text[end:].replace('path: third_party/','path: '+str(SOURCE/'third_party')+'/')
 spec=f'''name: focus_resize_qa
publish_to: none
environment:
  sdk: ^3.13.2
dependencies:
  flutter:
    sdk: flutter
  mbsketch:
    path: {SOURCE}
  shared_preferences_platform_interface: ^2.4.2
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
'''+text[start:end]+overrides
 (run/'pubspec.yaml').write_text(spec);shutil.copyfile(SOURCE/'pubspec.lock',run/'pubspec.lock')
 (run/'assets').symlink_to(SOURCE/'assets',target_is_directory=True)
 entry=(ROOT/'tool/profiling/text_focus_manual.dart.template').read_text()
 (run/'lib/main.dart').write_text(render_historical_entrypoint(entry,(SOURCE/'lib/presentation/editor_app.dart').read_text()))
 (run/'macos/Runner/AppDelegate.swift').write_text(template)
 config=run/'macos/Runner/Configs/AppInfo.xcconfig'
 config.write_text(config.read_text().replace('PRODUCT_BUNDLE_IDENTIFIER = com.mbsketch.focusqa.focusResizeQa','PRODUCT_BUNDLE_IDENTIFIER = '+bundle_id))
 for name in ['Release.entitlements','DebugProfile.entitlements']:
  shutil.copyfile(SOURCE/'macos/Runner'/name,run/'macos/Runner'/name)

 # Generated counter-app test is unrelated to this external QA entrypoint.
 command(['flutter','pub','get'],run,out/'pub.log')
 command(['flutter','analyze','--no-pub','lib/main.dart'],run,out/'analyze.log')
 command(['flutter','build','macos','--release','--no-pub'],run,out/'release.log')
 app=next((run/'build/macos/Build/Products/Release').glob('*.app'))
 command(['codesign','--verify','--deep','--strict',str(app)],ROOT,out/'signature.log')
 actual=plistlib.loads((app/'Contents/Info.plist').read_bytes())
 assert actual['CFBundleIdentifier']==bundle_id
 signed=subprocess.run(['codesign','-d','--entitlements',':-',str(app)],capture_output=True,check=True)
 signed_plist=plistlib.loads(signed.stdout)
 expected_plist=plistlib.loads((SOURCE/'macos/Runner/Release.entitlements').read_bytes())
 assert all(signed_plist.get(k)==v for k,v in expected_plist.items())
 extras={k:v for k,v in signed_plist.items() if k not in expected_plist}
 assert not (set(extras)-{'com.apple.security.get-task-allow'})
 (out/'entitlements-comparison.json').write_text(json.dumps({'source':expected_plist,'signed':signed_plist,'extras':extras},indent=2))
 (out/'signed-entitlements.plist').write_bytes(signed.stdout)
 manifest={'status':'Prepared; actual resize/input/focus gate not run','launched':False,'productionSha256':EXPECTED,'productionSource':str(SOURCE),'bundle':str(app),'routeID':route_id,'bundleIdentifier':bundle_id,'commandDirectory':str(pathlib.Path.home()/'Library/Containers'/bundle_id/'Data/Library/Application Support/FocusResizeQA'/route_id),'commandTool':str(out/'send_text_focus_resize_request.py'),'route':'atomic JSON file; 560 or1360; preserve actual height; no keyboard/menu/focus requests', 'keyboardObservation':'local unchanged keyDown events only; keyCodes48/36/49; scalar metadata; no text; token removed at termination','files':{}}
 for f in out.rglob('*'):
  if f.is_file()and not f.is_symlink()and('/Build/Products/'in str(f)or f.suffix in ['.swift','.dart','.yaml','.lock','.py','.entitlements','.xcconfig','.xib']):manifest['files'][str(f.relative_to(out))]=hashlib.sha256(f.read_bytes()).hexdigest()
 manifest['sourceFiles']={str(f.relative_to(SOURCE)):hashlib.sha256(f.read_bytes()).hexdigest()for f in (SOURCE/'lib').rglob('*.dart')}
 (out/'manifest.json').write_text(json.dumps(manifest,indent=2));print(out)
if __name__=='__main__':main()

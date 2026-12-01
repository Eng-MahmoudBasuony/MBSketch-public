import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

TOOL = Path(__file__).resolve().parents[1] / 'prepare_startup.py'
spec = importlib.util.spec_from_file_location('startup_preparer', TOOL)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class StartupPreparationTest(unittest.TestCase):
    def test_patch_inverse_for_all_settings(self):
        original = (module.ROOT / 'lib/features/editor/presentation/editor_window/editor_app.dart').read_text()
        for theme in ['system', 'light', 'dark']:
            for reduced in [False, True]:
                patched, replacements = module.patch_editor(original, theme, False)
                app = (module.ROOT / 'lib/app/bootstrap/mbsketch_app.dart').read_text()
                app_patched, app_replacements = module.patch_application(app, reduced)
                self.assertEqual('disableAnimations: true' in app_patched, reduced)
                for before, after in reversed(app_replacements):
                    app_patched = app_patched.replace(after, before, 1)
                self.assertEqual(app_patched, app)
                self.assertEqual(patched.count('await startupQaGate(() => mounted);'), 1)
                for before, after in reversed(replacements):
                    patched = patched.replace(after, before, 1)
                self.assertEqual(patched, original)

    def test_generated_main_seeds_isolated_settings_before_first_app_frame(self):
        for language in ['en','ar']:
            for theme in ['system','light','dark']:
                for palette in ['reference','classic']:
                    for mute in [False,True]:
                        main = module.render_main('/private/QA/Container',language,theme,palette,mute)
                        self.assertNotIn('@', main)
                        appearance_line = next(line for line in main.splitlines() if 'PreferencesAppearanceStore.key:' in line)
                        literal = appearance_line.split(': ',1)[1].strip().removesuffix(',')
                        self.assertEqual(json.loads(json.loads(literal)), {'mode':theme,'palette':palette})
                        self.assertIn('StartupSoundPreferences.key: '+('false' if mute else 'true'), main)
                        stages = ['await installCombinedQaPaths', 'SharedPreferencesAsyncPlatform.instance =',
                            'final appearance = PreferencesAppearanceStore().read();',
                            'await artwork.load();', 'runApp(MBSketchApp(']
                        offsets = [main.index(stage) for stage in stages]
                        self.assertEqual(offsets,sorted(offsets))
                        self.assertIn('initialAppearance: await appearance',main)
                        self.assertIn('initialStartupSoundEnabled: await sound',main)
                        self.assertIn('startupArtwork: artwork',main)
                        self.assertIn(json.dumps(language),main)

    def test_private_native_persistence_is_opt_in_and_seeded_once(self):
        private = 'com.mbsketch.startupqa.r123456abcdef'
        commit = 'a'*40
        main = module.render_main('/private/QA/Container','ar','dark','classic',True,
            persistent_preferences=True,bundle_id=private,source_commit=commit)
        self.assertNotIn('@',main)
        self.assertNotIn('InMemorySharedPreferencesAsync',main)
        self.assertNotIn('SharedPreferencesAsyncPlatform.instance =',main)
        self.assertIn("backendType != 'SharedPreferencesAsyncFoundation'",main)
        self.assertIn("if (await preferences.getBool(sentinel) != true) {",main)
        guard = main.index('if (await preferences.getBool(sentinel) != true)')
        writes = [main.index('await preferences.setString'),main.index('await preferences.setBool(sentinel, true);')]
        self.assertTrue(all(index>guard for index in writes))
        self.assertIn('seededThisLaunch',main)
        self.assertIn(private,main)
        self.assertIn(commit,main)
        self.assertNotIn('remove(',main)
        self.assertNotIn('clear(',main)
        self.assertNotIn('suiteName:',main)
        for bad_bundle,bad_commit in [('com.mbsketch.app',commit),(private,'short')]:
            with self.assertRaisesRegex(ValueError,'exact private bundle'):
                module.render_main('/private','en','system','reference',False,
                    persistent_preferences=True,bundle_id=bad_bundle,source_commit=bad_commit)

    def test_fast_fixture_omits_stage_gate_without_faking_ready(self):
        original = (module.ROOT/'lib/features/editor/presentation/editor_window/editor_app.dart').read_text()
        patched, replacements = module.patch_editor(original,'dark',False,stage_gate=False)
        self.assertEqual(patched,original)
        self.assertEqual(replacements,[])
        main = module.render_main('/private','en','dark','reference',False,stage_gate=False)
        self.assertIn("'stageGateEnabled':false",main)
        self.assertIn('private-entry-prepared-not-ready',main)
        self.assertNotIn('ready=true',main)
        self.assertIn('await artwork.load();',main)
        application = (module.ROOT / 'lib/app/bootstrap/mbsketch_app.dart').read_text()
        reduced, patches = module.patch_application(application, True)
        self.assertNotIn('await startupQaGate',reduced)
        for before,after in reversed(patches):reduced=reduced.replace(after,before,1)
        self.assertEqual(reduced,application)

    def test_reference_content_request_is_native_only_optional_and_invertible(self):
        original = (module.ROOT/'macos/Runner/MainFlutterWindow.swift').read_text()
        self.assertEqual(module.patch_native_window(original,False),(original,[]))
        patched,replacements = module.patch_native_window(original,True)
        self.assertIn('let qaTarget = NSSize(width: 1672 / qaScale, height: 941 / qaScale)',patched)
        self.assertIn('self.setContentSize(qaTarget)',patched)
        self.assertLess(patched.index('self.setContentSize'),patched.index('RegisterGeneratedPlugins'))
        for prohibited in ['makeKey','activate(', 'makeFirstResponder','becomeFirstResponder','Timer']:
            self.assertNotIn(prohibited,module.NATIVE_REFERENCE_ADAPTER)
        for before,after in reversed(replacements):patched=patched.replace(after,before,1)
        self.assertEqual(patched,original)
        with self.assertRaisesRegex(ValueError,'missing/ambiguous'):
            module.patch_native_window(original+original,True)

    def test_reference_content_records_actual_metrics_for_gated_and_fast_variants(self):
        gate = module.render_gate('private','source','nonce',True)
        self.assertNotIn('@',gate)
        self.assertIn("'viewport':await startupQaViewport()",gate)
        self.assertIn('view.physicalSize.width == 1672',gate)
        self.assertIn('view.physicalSize.height == 941',gate)
        self.assertIn('(view.devicePixelRatio - scale).abs()',gate)
        for enabled in [False,True]:
            main=module.render_main('/private','en','dark','reference',False,
                stage_gate=enabled,reference_content_size=True)
            self.assertNotIn('@',main)
            self.assertEqual(main.count('addPostFrameCallback'),1)
            self.assertIn('first-framework-post-frame-not-app-ready',main)
            self.assertIn("'validForReferenceComparison':false",main)
            self.assertIn("viewport['referenceContentMatch']",main)
        default=module.render_main('/private','en','dark','reference',False)
        self.assertNotIn('addPostFrameCallback',default)
        self.assertNotIn('startupQaViewport',module.render_gate('private','source','nonce'))

    def test_passive_diagnostic_hooks_are_optional_and_exactly_reversible(self):
        editor=(module.ROOT/'lib/features/editor/presentation/editor_window/editor_app.dart').read_text()
        native=(module.ROOT/'macos/Runner/MainFlutterWindow.swift').read_text()
        for gate in [False,True]:
            patched,replacements=module.patch_editor(editor,'dark',False,gate,True)
            self.assertEqual(patched.count('startupQaAttachIntro(intro, startup);'),1)
            self.assertEqual(patched.count('startupQaCloseDiagnostics();'),1)
            self.assertLess(patched.index('intro = StartupIntroCubit('),patched.index('startupQaAttachIntro'))
            for before,after in reversed(replacements):patched=patched.replace(after,before,1)
            self.assertEqual(patched,editor)
        for size in [False,True]:
            patched,replacements=module.patch_native_window(native,size,True)
            for before,after in reversed(replacements):patched=patched.replace(after,before,1)
            self.assertEqual(patched,native)
        main=module.render_main('/private','en','dark','reference',False,intro_diagnostics=True)
        self.assertLess(main.index('startupQaBeginDiagnostics();'),main.index('runApp('))
        helper=module.render_gate('private','source','nonce',intro_diagnostics=True)
        self.assertNotRegex(helper,r'@[A-Z_]+@')
        for prohibited in ['Timer(', 'ensureVisualUpdate(', 'scheduleFrame(', 'requestFocus(', 'activate(']:
            self.assertNotIn(prohibited,module.DIAGNOSTIC_DART+module.DIAGNOSTIC_NATIVE+module.DIAGNOSTIC_CHANNEL)
        self.assertIn('removeTimingsCallback(_timings)',helper)
        self.assertIn('removeObserver(this)',helper)
        self.assertIn('await _introSubscription?.cancel()',helper)
        self.assertIn('await _startupSubscription?.cancel()',helper)
        self.assertLess(helper.index('_closed = true;'),helper.index("invokeMapMethod<String,Object?>('finish')"))
        self.assertEqual(module.DIAGNOSTIC_DART.count('.writeAsString('),1)
        self.assertIn('NotificationCenter.default.removeObserver(observer)',module.DIAGNOSTIC_NATIVE)
        self.assertIn('NSWindow.willCloseNotification',module.DIAGNOSTIC_NATIVE)
        self.assertIn('NSApplication.willTerminateNotification',module.DIAGNOSTIC_NATIVE)
        self.assertIn("native?['bundleId'] == qaBundleId && native?['pid'] == pid",helper)
        self.assertIn('Timeline.now',helper)
        self.assertIn('ProcessInfo.processInfo.systemUptime',module.DIAGNOSTIC_NATIVE)

    def test_actual_dart_bounded_append_caps_overflow_ranges_and_late_cleanup(self):
        dart=shutil.which('dart')
        self.assertIsNotNone(dart)
        function=module.DIAGNOSTIC_DART.split('  void _append(',1)[1].split('  void _event(',1)[0]
        program='''import 'dart:convert';
bool _closed=false;
final overflow=<String,int>{'events':0};
final ranges=<String,Map<String,Object?>>{};
void _append('''+function+'''
void main() {
  final values=<Map<String,Object?>>[];
  for(var i=0;i<500;i++) {
    _append('events',values,{'utcUs':i,'timelineUs':i*2},128);
  }
  final before=jsonEncode([values,overflow,ranges]);
  _closed=true;
  _append('events',values,{'utcUs':9000,'timelineUs':18000},128);
  print(jsonEncode({'length':values.length,'overflow':overflow['events'],
    'range':ranges['events'],'lateCallbackUnchanged':before==jsonEncode([values,overflow,ranges])}));
}
'''
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/'bounded.dart';path.write_text(program)
            result=subprocess.run([dart,str(path)],capture_output=True,text=True,check=True)
        data=json.loads(result.stdout)
        self.assertEqual(data['length'],128)
        self.assertEqual(data['overflow'],372)
        self.assertEqual(data['range']['count'],500)
        self.assertEqual(data['range']['firstUtcUs'],0)
        self.assertEqual(data['range']['lastUtcUs'],499)
        self.assertTrue(data['lateCallbackUnchanged'])

    def test_actual_dart_ready_at_attach_creates_no_late_subscriptions(self):
        dart=shutil.which('dart')
        self.assertIsNotNone(dart)
        attach='  void attach('+module.DIAGNOSTIC_DART.split('  void attach(',1)[1].split('  Future<void> finish(',1)[0]
        finish='  Future<void> finish('+module.DIAGNOSTIC_DART.split('  Future<void> finish(',1)[1].split('    final send = _stamp();',1)[0]+'  }\n'
        program=r"""import 'dart:async';
import 'dart:convert';
enum Stage { catalog }
enum Status { loading }
class StartupState {
  final stage=Stage.catalog, status=Status.loading;
  String? get error=>null;
}
class StartupIntroState {
  StartupIntroState(this.readyPresented);
  final bool readyPresented;
  final startup=StartupState();
  final progress=0.0;
  final presented=false, motionDone=false, transitioned=false, reduceMotion=false;
  String? get error=>null;
}
class Tracking<T> {
  int active=0, listens=0;
  late final StreamController<T> controller=StreamController<T>.broadcast(
    onListen:(){active++;listens++;},onCancel:(){active--;});
  Stream<T> get stream=>controller.stream;
}
class StartupIntroCubit {
  StartupIntroCubit(bool ready):state=StartupIntroState(ready);
  final StartupIntroState state;
  final tracking=Tracking<StartupIntroState>();
  Stream<StartupIntroState> get stream=>tracking.stream;
}
class StartupCubit {
  final tracking=Tracking<StartupState>();
  Stream<StartupState> get stream=>tracking.stream;
}
class WidgetsBinding {
  static final instance=WidgetsBinding();
  void removeObserver(Object observer) {}
  void removeTimingsCallback(Object callback) {}
}
class Harness {
  bool _closed=false;
  int _bucket=-1;
  String? _milestone;
  StreamSubscription<StartupIntroState>? _introSubscription;
  StreamSubscription<StartupState>? _startupSubscription;
  final intro=<Map<String,Object?>>[];
  static const introLimit=64;
  Map<String,Object?> _stamp()=>{};
  void _append(String key,List<Map<String,Object?>> list,Map<String,Object?> data,int limit) {list.add(data);}
  void _event(String phase,Map<String,Object?> data) {}
  void _timings(Object ignored) {}
"""+attach+finish+r"""}
Future<void> main() async {
  final ready=StartupIntroCubit(true), startup=StartupCubit(), closed=Harness();
  closed.attach(ready,startup);
  await Future<void>.value();
  final normal=StartupIntroCubit(false), other=StartupCubit(), live=Harness();
  live.attach(normal,other);
  final activeBefore=normal.tracking.active+other.tracking.active;
  await live.finish('state-close');
  live.attach(normal,other);
  print(jsonEncode({'readyAttachListens':ready.tracking.listens+startup.tracking.listens,
    'normalActiveBefore':activeBefore,'activeAfterClose':normal.tracking.active+other.tracking.active,
    'normalTotalListens':normal.tracking.listens+other.tracking.listens}));
}
"""
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/'attach.dart';path.write_text(program)
            result=subprocess.run([dart,str(path)],capture_output=True,text=True,check=True)
        data=json.loads(result.stdout)
        self.assertEqual(data['readyAttachListens'],0)
        self.assertEqual(data['normalActiveBefore'],2)
        self.assertEqual(data['activeAfterClose'],0)
        self.assertEqual(data['normalTotalListens'],2)

    def test_reference_child_retains_original_controller_view_and_truthful_host(self):
        original=(module.ROOT/'macos/Runner/MainFlutterWindow.swift').read_text()
        for diagnostics in [False,True]:
            patched,replacements=module.patch_native_window(original,True,diagnostics)
            self.assertIn('qaReferenceHost.addChild(flutterViewController)',patched)
            self.assertIn('qaReferenceHost.view.addSubview(qaFlutterWrapper)',patched)
            self.assertIn('let qaFlutterWrapper = flutterViewController.view\n',patched)
            self.assertNotIn('flutterViewController.view!',patched)
            self.assertIn('qaFlutterWrapper.autoresizingMask = []',patched)
            self.assertIn('qaHostSize.height - qaTarget.height',patched)
            self.assertNotRegex(patched,r'flutterViewController\.view\s*=')
            self.assertIn('RegisterGeneratedPlugins(registry: flutterViewController)',patched)
            self.assertIn('wrapper.convertToBacking(wrapper.bounds)',patched)
            self.assertIn('window.convertToScreen(inWindow)',patched)
            for field in ['windowFrameX','windowFrameY','windowFrameWidth','windowFrameHeight','childInWindowX','childInWindowY','childInWindowWidth','childInWindowHeight']:
                self.assertIn('\"'+field+'\":',patched)
            self.assertIn('"hostContentHeight":host.height',patched)
            self.assertIn('"childContainedInHost":host.contains(wrapper.frame)',patched)
            for before,after in reversed(replacements):patched=patched.replace(after,before,1)
            self.assertEqual(patched,original)
        self.assertEqual(module.patch_native_window(original,False),(original,[]))

    def test_actual_dart_reference_oracle_accepts_only_measured_child941(self):
        dart=shutil.which('dart');self.assertIsNotNone(dart)
        expression=module.VIEWPORT_HELPER.split("  final scale =",1)[1].split("  return {",1)[0]
        program=r"""import 'dart:convert';
const qaBundleId='private'; const pid=321;
class Size {Size(this.width,this.height);final double width,height;}
class View {View(double height,double dpr):physicalSize=Size(1672,height),devicePixelRatio=dpr;final Size physicalSize;final double devicePixelRatio;}
bool matches(Map<String,Object?>? native,View view) {
  final scale ="""+expression+r"""
  return match;
}
void main() {
  final native=<String,Object?>{'bundleId':'private','pid':321,'backingScale':2,
    'fixture':'fixed-public-child-reference-only','childContainedInHost':true,
    'hostContentWidth':836,'hostContentHeight':471,
    'contentWidth':836,'contentHeight':470.5,'childBackingWidth':1672,'childBackingHeight':941};
  print(jsonEncode([
    matches(native,View(941,2)),
    matches({...native,'contentHeight':471,'childBackingHeight':942},View(942,2)),
    matches(native,View(942,2)),
    matches({...native,'childContainedInHost':false},View(941,2)),
    matches({...native,'bundleId':'userapp'},View(941,2)),
    matches({...native,'pid':99},View(941,2)),
    matches(native,View(941,1)),
    matches({...native,'childBackingHeight':940},View(941,2)),
    matches(null,View(941,2)),
  ]));
}
"""
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/'oracle.dart';path.write_text(program)
            result=subprocess.run([dart,str(path)],capture_output=True,text=True,check=True)
        self.assertEqual(json.loads(result.stdout),[True]+[False]*8)

    def test_theme_is_seeded_in_main_instead_of_patching_application_owner(self):
        original = (module.ROOT / 'lib/features/editor/presentation/editor_window/editor_app.dart').read_text()
        patched = [module.patch_editor(original,mode,False)[0] for mode in ['system','light','dark']]
        self.assertEqual(patched[0],patched[1])
        self.assertEqual(patched[1],patched[2])
        self.assertNotIn('ThemeMode mode =',patched[0])

    def test_missing_or_ambiguous_stage_refuses_patch(self):
        original = (module.ROOT / 'lib/features/editor/presentation/editor_window/editor_app.dart').read_text()
        marker = '      case StartupStage.catalog:\n'
        for malformed in [original.replace(marker, ''), original + marker]:
            with self.assertRaisesRegex(ValueError, 'missing/ambiguous'):
                module.patch_editor(malformed, 'light', False)

    def test_actual_dart_envelope_rejects_stale_or_foreign_commands(self):
        # Execute the exact function emitted into QA; no mirrored Python oracle.
        dart = shutil.which('dart')
        self.assertIsNotNone(dart, 'Dart runtime required; do not silently skip transport validation')
        function = module.GATE.split('bool matchesStartupQaCommand', 1)[1].split('\nFuture<void> startupQaGate', 1)[0]
        program = 'import "dart:convert";\nbool matchesStartupQaCommand' + function + '''
void main() {
  final ready = <String,Object>{'bundleId':'private.bundle','sourceCommit':'commit',
    'nonce':'private-nonce','pid':123,'attempt':2};
  final command = {...ready, 'proceed':true};
  final results = <bool>[matchesStartupQaCommand(command, ready, 'proceed')];
  for (final key in ready.keys) {
    results.add(matchesStartupQaCommand({...command, key:'wrong'}, ready, 'proceed'));
    final missing = {...command}..remove(key);
    results.add(matchesStartupQaCommand(missing, ready, 'proceed'));
  }
  results.add(matchesStartupQaCommand({...command, 'attempt':1}, ready, 'proceed'));
  results.add(matchesStartupQaCommand({...command, 'proceed':false}, ready, 'proceed'));
  results.add(matchesStartupQaCommand({...command, 'proceed':1}, ready, 'proceed'));
  results.add(matchesStartupQaCommand(command, ready, 'fail'));
  results.add(matchesStartupQaCommand(null, ready, 'proceed'));
  results.add(matchesStartupQaCommand({...ready, 'fail':true}, ready, 'fail'));
  print(jsonEncode(results));
}
'''
        with tempfile.TemporaryDirectory() as directory:
            script = Path(directory) / 'check.dart'
            script.write_text(program)
            process = subprocess.run([dart, str(script)], capture_output=True, text=True, timeout=30, check=True)
        self.assertEqual(json.loads(process.stdout), [True] + [False] * 15 + [True])

    def test_inventory_keeps_symlinks_distinct(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'real').write_text('resource')
            (root / 'alias').symlink_to('real')
            result = module.inventory(root)
        self.assertEqual(result['symlinks'], {'alias':'real'})
        self.assertEqual(set(result['files']), {'real'})


if __name__ == '__main__':
    unittest.main()

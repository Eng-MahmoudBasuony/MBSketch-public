"""Prepare isolated startup QA from a clean commit; never launch or activate.

Default is source preparation only. --build explicitly runs sequential SDK work.
QA gates do not measure production startup speed and are excluded from timing.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tarfile
import uuid
from urllib.parse import urlparse, unquote

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))
from tool.profiling.qa_source_layout import detect_source_layout, adapt_dart_template


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inventory(root):
    files, links = {}, {}
    for current, dirs, names in os.walk(root, followlinks=False):
        folder = Path(current)
        for name in list(dirs):
            path = folder / name
            if path.is_symlink():
                links[str(path.relative_to(root))] = os.readlink(path)
                dirs.remove(name)
        for name in names:
            path = folder / name
            key = str(path.relative_to(root))
            if path.is_symlink():
                links[key] = os.readlink(path)
            elif path.is_file():
                files[key] = sha(path)
    return {'files':files, 'symlinks':links}


def native_preferences_source_audit(root):
    config = root / '.dart_tool/package_config.json'
    package = next(p for p in json.loads(config.read_text())['packages']
                   if p['name'] == 'shared_preferences_foundation')
    uri = urlparse(package['rootUri'])
    location = Path(unquote(uri.path)) if uri.scheme == 'file' else (config.parent / package['rootUri']).resolve()
    dart = location / 'lib/src/shared_preferences_async_foundation.dart'
    swift = location / 'darwin/shared_preferences_foundation/Sources/shared_preferences_foundation/SharedPreferencesPlugin.swift'
    if 'return SharedPreferencesPigeonOptions();' not in dart.read_text():
        raise ValueError('Native defaults option path changed; inspect before persistence QA')
    text = swift.read_text()
    if 'UserDefaults(suiteName: options.suiteName)' not in text or 'options.suiteName ?? Bundle.main.bundleIdentifier' not in text:
        raise ValueError('Foundation app-domain binding changed; inspect before persistence QA')
    return {'packageRoot':str(location), 'dartSourceSha256':sha(dart), 'swiftSourceSha256':sha(swift),
            'basis':'Actual default SharedPreferencesAsync options send nil suite; Foundation uses the main bundle identifier for the app preference domain.',
            'actualProcessAndDiskRestorePending':True}


GATE = r'''// QA only: bounded transport, no production timeout or input/focus injection.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
@VIEWPORT_DECLARATIONS@
const qaBundleId = @BUNDLE@;
const qaSourceCommit = @COMMIT@;
const qaNonce = @NONCE@;
const qaGateDeadline = Duration(seconds:180);
late String startupQaSupport;
var _attempt = 0;

bool matchesStartupQaCommand(Object? value, Map<String,Object> ready, String action) {
  if (value is! Map || value[action] != true) return false;
  for (final key in ['bundleId','sourceCommit','nonce','pid','attempt']) {
    if (value[key] != ready[key]) return false;
  }
  return true;
}

Future<void> startupQaGate(bool Function() active) async {
  final attempt = ++_attempt;
  await WidgetsBinding.instance.endOfFrame;
  if (!active()) return;
  final directory = Directory(startupQaSupport);
  final record = <String,Object>{'phase':'catalog-gate-after-first-frame', 'attempt':attempt,
    'pid':pid, 'epochUs':DateTime.now().toUtc().microsecondsSinceEpoch,
    'support':startupQaSupport, 'bundleId':qaBundleId,
    'sourceCommit':qaSourceCommit, 'nonce':qaNonce, 'deadlineMs':qaGateDeadline.inMilliseconds@GATE_VIEWPORT@};
  Future<void> event(String phase) async {
    await File('${directory.path}/attempts.jsonl').writeAsString(
    '${jsonEncode({...record, "phase":phase, "epochUs":DateTime.now().toUtc().microsecondsSinceEpoch})}\n',
    mode:FileMode.append, flush:true);
  }
  await event('catalog-gate-after-first-frame');
  final ready = File('${directory.path}/ready-stage.json');
  final pending = File('${ready.path}.pending');
  await pending.writeAsString(jsonEncode(record), flush:true);
  await pending.rename(ready.path);
  stdout.writeln('STARTUP_QA_GATE ${jsonEncode(record)}');
  final proceed = File('${directory.path}/proceed.json');
  final fail = File('${directory.path}/fail.json');
  Future<bool> accepts(File file, String action) async {
    if (!await file.exists() || await file.length() > 16384) return false;
    try {
      return matchesStartupQaCommand(jsonDecode(await file.readAsString()), record, action);
    } on FormatException {
      return false;
    }
  }
  final deadline = Stopwatch()..start();
  while (active() && deadline.elapsed < qaGateDeadline) {
    if (await accepts(proceed, 'proceed')) {
      await proceed.delete();
      await event('matching-proceed-accepted');
      if (await accepts(fail, 'fail')) {
        await fail.delete();
        await event('matching-one-shot-failure-accepted');
        throw StateError('QA injected startup failure');
      }
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds:100));
  }
  deadline.stop();
  if (!active()) {
    await event('gate-canceled-on-close');
    return;
  }
  await event('qa-transport-deadline-failure');
  await File('${directory.path}/qa-failure.json').writeAsString(
    jsonEncode({...record, 'phase':'qa-transport-deadline-failure', 'valid':false}), flush:true);
  throw StateError('QA transport deadline: preserve attempt; not a production startup failure');
}
'''

MAIN = r'''// Isolated actual startup presentation; no automated editor/UI actions.
import 'package:flutter/material.dart';
@PREFERENCE_IMPORTS@
import 'app/bootstrap/mbsketch_app.dart';
import 'features/appearance/data/appearance_store.dart';
import 'features/startup/data/startup_sound_preferences.dart';
import 'features/startup/data/startup_artwork_assets.dart';
import 'focus_qa_paths.dart';
import 'startup_qa_gate.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final paths = await installCombinedQaPaths(@CONTAINER@);
  startupQaSupport = paths.support;
  await File('${paths.support}/startup-prepared-entry.json').writeAsString(jsonEncode({
    'phase':'private-entry-prepared-not-ready', 'pid':pid,
    'epochUs':DateTime.now().toUtc().microsecondsSinceEpoch,
    'bundleId':@BUNDLE@, 'sourceCommit':@COMMIT@, 'nonce':qaNonce,
    'stageGateEnabled':@STAGE_GATE@, 'support':paths.support,
  }), flush:true);
@PREFERENCE_SETUP@
  final appearance = PreferencesAppearanceStore().read();
  final sound = StartupSoundPreferences().readEnabled();
  final artwork = StartupArtworkAssets();
  await artwork.load();
@DIAGNOSTIC_START@
  runApp(MBSketchApp(
    initialAppearance: await appearance,
    initialStartupSoundEnabled: await sound,
    startupArtwork: artwork,
  ));
@FRAME_OBSERVER@
}
'''


MEMORY_IMPORTS = """import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';"""
MEMORY_SETUP = r'''  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.withData({
    'mbsketch.language': @LANGUAGE@,
    PreferencesAppearanceStore.key: @APPEARANCE@,
    StartupSoundPreferences.key: @SOUND@,
  });
'''

PERSISTENT_IMPORTS = """import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';"""
PERSISTENT_SETUP = r'''  // Registered real Foundation transport; private signed app identity owns
  // the default UserDefaults domain. Never use an explicit suite/user domain.
  final backendType = SharedPreferencesAsyncPlatform.instance.runtimeType.toString();
  if (backendType != 'SharedPreferencesAsyncFoundation') {
    throw StateError('QA requires actual native Foundation preferences');
  }
  final preferences = SharedPreferencesAsync();
  const sentinel = 'mbsketch.qa.startupSeeded.v1';
  var seededThisLaunch = false;
  if (await preferences.getBool(sentinel) != true) {
    await preferences.setString('mbsketch.language', @LANGUAGE@);
    await preferences.setString(PreferencesAppearanceStore.key, @APPEARANCE@);
    await preferences.setBool(StartupSoundPreferences.key, @SOUND@);
    await preferences.setBool(sentinel, true);
    seededThisLaunch = true;
  }
  await File('${paths.support}/preferences-before-runApp.json').writeAsString(jsonEncode({
    'phase':'native-preferences-readback-before-runApp', 'pid':pid,
    'epochUs':DateTime.now().toUtc().microsecondsSinceEpoch,
    'bundleId':@BUNDLE@, 'sourceCommit':@COMMIT@, 'nonce':qaNonce,
    'nativeBackendType':backendType, 'seededThisLaunch':seededThisLaunch,
    'language':await preferences.getString('mbsketch.language'),
    'appearanceRaw':await preferences.getString(PreferencesAppearanceStore.key),
    'startupSoundEnabled':await preferences.getBool(StartupSoundPreferences.key),
    'domainBasis':'Foundation nil suite defaults; private Bundle.main.bundleIdentifier',
    'crossProcessRestoreNotProvedByThisRecord':true,
  }), flush:true);
'''



REFERENCE_PHYSICAL_SIZE = (1672,941)
VIEWPORT_HELPER = r"""
Future<Map<String,Object?>> startupQaViewport() async {
  final view = WidgetsBinding.instance.platformDispatcher.views.single;
  final native = await const MethodChannel('mbsketch.startupqa.viewport')
      .invokeMapMethod<String,Object?>('status');
  final scale = native?['backingScale'];
  final width = native?['contentWidth'];
  final height = native?['contentHeight'];
  final backingWidth = native?['childBackingWidth'];
  final backingHeight = native?['childBackingHeight'];
  final match = native != null && native['bundleId'] == qaBundleId &&
      native['pid'] == pid && scale is num && scale > 0 &&
      native['fixture'] == 'fixed-public-child-reference-only' &&
      native['childContainedInHost'] == true &&
      backingWidth == 1672 && backingHeight == 941 &&
      width is num && height is num &&
      (width * scale - 1672).abs() < 0.01 &&
      (height * scale - 941).abs() < 0.01 &&
      view.physicalSize.width == 1672 && view.physicalSize.height == 941 &&
      (view.devicePixelRatio - scale).abs() < 0.0001;
  return {'native':native, 'physicalWidth':view.physicalSize.width,
    'physicalHeight':view.physicalSize.height,'devicePixelRatio':view.devicePixelRatio,
    'referenceContentMatch':match};
}
"""
FRAME_OBSERVER = r"""  WidgetsBinding.instance.addPostFrameCallback((_) async {
    try {
      final viewport = await startupQaViewport();
      await File('${paths.support}/first-frame-viewport.json').writeAsString(jsonEncode({
        'phase':'first-framework-post-frame-not-app-ready','pid':pid,
        'epochUs':DateTime.now().toUtc().microsecondsSinceEpoch,
        'bundleId':qaBundleId,'sourceCommit':qaSourceCommit,'nonce':qaNonce,
        'viewport':viewport,'validForReferenceComparison':viewport['referenceContentMatch'],
      }),flush:true);
    } catch (error) {
      await File('${paths.support}/first-frame-viewport.json').writeAsString(jsonEncode({
        'phase':'qa-viewport-observation-failure','pid':pid,'bundleId':qaBundleId,
        'sourceCommit':qaSourceCommit,'nonce':qaNonce,'error':error.toString(),
        'validForReferenceComparison':false,
      }),flush:true);
    }
  });"""
NATIVE_REFERENCE_CONTROLLER = r"""    // QA reference-only fixture: original Flutter controller/view stay intact.
    let qaFlutterWrapper = flutterViewController.view
    let qaReferenceHost = NSViewController()
    qaReferenceHost.view = NSView()
    qaReferenceHost.addChild(flutterViewController)
    qaReferenceHost.view.addSubview(qaFlutterWrapper)
    self.contentViewController = qaReferenceHost"""
NATIVE_REFERENCE_ADAPTER = r"""
    // AppKit may round the host to471pt/942px. Keep that observation truthful.
    // Fixed public child viewport is reference-capture only, never acceptance
    // evidence for keyboard, responsive layout, startup speed or audio.
    let qaScale = self.backingScaleFactor
    precondition(qaScale.isFinite && qaScale > 0, "Invalid QA backing scale")
    let qaTarget = NSSize(width: 1672 / qaScale, height: 941 / qaScale)
    self.setContentSize(qaTarget)
    let qaHostSize = self.contentView?.bounds.size ?? .zero
    qaFlutterWrapper.autoresizingMask = []
    qaFlutterWrapper.frame = NSRect(x: 0, y: max(0, qaHostSize.height - qaTarget.height),
                                   width: qaTarget.width, height: qaTarget.height)
    let qaViewport = FlutterMethodChannel(name: "mbsketch.startupqa.viewport", binaryMessenger: flutterViewController.engine.binaryMessenger)
    qaViewport.setMethodCallHandler { [weak self, weak qaFlutterWrapper] call, result in
      guard call.method == "status", let window = self, let wrapper = qaFlutterWrapper else {
        result(FlutterMethodNotImplemented); return
      }
      let host = window.contentView?.bounds ?? .zero
      let backing = wrapper.convertToBacking(wrapper.bounds)
      let inWindow = wrapper.convert(wrapper.bounds, to: nil)
      let screen = window.convertToScreen(inWindow)
      result(["windowFrameX":window.frame.origin.x,"windowFrameY":window.frame.origin.y,
        "windowFrameWidth":window.frame.width,"windowFrameHeight":window.frame.height,
        "childInWindowX":inWindow.origin.x,"childInWindowY":inWindow.origin.y,
        "childInWindowWidth":inWindow.width,"childInWindowHeight":inWindow.height,
        "hostContentWidth":host.width,"hostContentHeight":host.height,
        "contentWidth":wrapper.bounds.width,"contentHeight":wrapper.bounds.height,
        "childBackingWidth":backing.width,"childBackingHeight":backing.height,
        "childFrameX":wrapper.frame.origin.x,"childFrameY":wrapper.frame.origin.y,
        "childContainedInHost":host.contains(wrapper.frame),
        "childScreenX":screen.origin.x,"childScreenY":screen.origin.y,
        "childScreenWidth":screen.width,"childScreenHeight":screen.height,
        "nativeScreenFrameX":window.screen?.frame.origin.x ?? 0,
        "nativeScreenFrameY":window.screen?.frame.origin.y ?? 0,
        "nativeScreenFrameHeight":window.screen?.frame.height ?? 0,
        "fixture":"fixed-public-child-reference-only",
        "backingScale":window.backingScaleFactor,"windowNumber":window.windowNumber,
        "bundleId":Bundle.main.bundleIdentifier ?? "unknown",
        "pid":ProcessInfo.processInfo.processIdentifier])
    }
"""


DIAGNOSTIC_DART = r'''// QA only: passive bounded observations, never a production timing policy.
StartupQaDiagnostics? startupQaDiagnostics;
void startupQaBeginDiagnostics() {
  startupQaDiagnostics = StartupQaDiagnostics();
}
void startupQaAttachIntro(StartupIntroCubit intro, StartupCubit startup) {
  startupQaDiagnostics?.attach(intro, startup);
}
void startupQaCloseDiagnostics() {
  unawaited(startupQaDiagnostics?.finish('state-close') ?? Future<void>.value());
}

class StartupQaDiagnostics extends WidgetsBindingObserver {
  static const eventLimit = 128, introLimit = 64, frameLimit = 2048;
  final events = <Map<String,Object?>>[], intro = <Map<String,Object?>>[], frames = <Map<String,Object?>>[];
  final overflow = <String,int>{'events':0,'intro':0,'frames':0};
  final ranges = <String,Map<String,Object?>>{};
  final startClock = <String,int>{'utcUs':DateTime.now().toUtc().microsecondsSinceEpoch,'timelineUs':Timeline.now};
  StreamSubscription<StartupIntroState>? _introSubscription;
  StreamSubscription<StartupState>? _startupSubscription;
  bool _closed = false;
  int _bucket = -1;
  String? _milestone;
  int? firstVsyncUs, lastVsyncUs;
  int frameCount = 0;
  StartupQaDiagnostics() {
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addTimingsCallback(_timings);
    _event('observer-installed', {'lifecycle':WidgetsBinding.instance.lifecycleState?.name});
  }
  Map<String,Object?> _stamp() => {'utcUs':DateTime.now().toUtc().microsecondsSinceEpoch,'timelineUs':Timeline.now};
  void _append(String key, List<Map<String,Object?>> list, Map<String,Object?> entry, int limit) {
    if (_closed) return;
    final range = ranges.putIfAbsent(key,() => {'firstUtcUs':entry['utcUs'],'firstTimelineUs':entry['timelineUs'],'count':0});
    range['lastUtcUs'] = entry['utcUs']; range['lastTimelineUs'] = entry['timelineUs'];
    range['count'] = (range['count'] as int)+1;
    if (list.length < limit) { list.add(entry); } else { overflow[key] = overflow[key]! + 1; }
  }
  void _event(String phase, Map<String,Object?> values) => _append('events',events,
    {..._stamp(),'phase':phase,'framesEnabled':WidgetsBinding.instance.framesEnabled,...values},eventLimit);
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _event('lifecycle',{'state':state.name});
  void _timings(List<FrameTiming> timings) {
    if (_closed) return;
    for (final timing in timings) {
      frameCount++;
      final vsync = timing.timestampInMicroseconds(FramePhase.vsyncStart);
      firstVsyncUs ??= vsync;
      lastVsyncUs = vsync;
      _append('frames',frames,{..._stamp(),'frameNumber':timing.frameNumber,
        'vsyncStartUs':vsync,'buildStartUs':timing.timestampInMicroseconds(FramePhase.buildStart),
        'buildFinishUs':timing.timestampInMicroseconds(FramePhase.buildFinish),
        'rasterStartUs':timing.timestampInMicroseconds(FramePhase.rasterStart),
        'rasterFinishUs':timing.timestampInMicroseconds(FramePhase.rasterFinish),
        'buildUs':timing.buildDuration.inMicroseconds,'rasterUs':timing.rasterDuration.inMicroseconds,
        'totalSpanUs':timing.totalSpan.inMicroseconds},frameLimit);
    }
  }
  void attach(StartupIntroCubit controller, StartupCubit startup) {
    if (_closed || _introSubscription != null) return;
    void observe(StartupIntroState state) {
      if (_closed) return;
      final bucket = (state.progress * 20).floor();
      final milestone = '${state.startup.stage.name}/${state.startup.status.name}/${state.presented}/${state.motionDone}/${state.transitioned}/${state.readyPresented}/${state.reduceMotion}/${state.error != null}';
      if (bucket != _bucket || milestone != _milestone) {
        _bucket = bucket; _milestone = milestone;
        _append('intro',intro,{..._stamp(),'progress':state.progress,'stage':state.startup.stage.name,
          'status':state.startup.status.name,'presented':state.presented,'motionDone':state.motionDone,
          'transitioned':state.transitioned,'readyPresented':state.readyPresented,'reduceMotion':state.reduceMotion,
          'hasError':state.error != null},introLimit);
      }
      if (state.readyPresented) unawaited(finish('ready-presented'));
    }
    observe(controller.state);
    if (_closed) return;
    _introSubscription = controller.stream.listen(observe);
    _startupSubscription = startup.stream.listen((state) => _event('preparation',{
      'stage':state.stage.name,'status':state.status.name,'hasError':state.error != null}));
    _event('intro-bound',{});
  }
  Future<void> finish(String reason) async {
    if (_closed) return;
    _event('snapshot',{'reason':reason});
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    WidgetsBinding.instance.removeTimingsCallback(_timings);
    await _introSubscription?.cancel();
    await _startupSubscription?.cancel();
    final send = _stamp();
    Map<String,Object?>? native;
    String? nativeError;
    try {
      native = await const MethodChannel('mbsketch.startupqa.diagnostics').invokeMapMethod<String,Object?>('finish');
    } catch (error) { nativeError = error.toString(); }
    final receive = _stamp();
    await File('$startupQaSupport/intro-diagnostics.json').writeAsString(jsonEncode({
      'phase':'passive-diagnostic-snapshot-not-acceptance','bundleId':qaBundleId,'sourceCommit':qaSourceCommit,
      'nonce':qaNonce,'pid':pid,'reason':reason,'partial':reason != 'ready-presented',
      'startClock':startClock,'sendClock':send,'receiveClock':receive,
      'native':native,'nativeError':nativeError,'nativeIdentityMatches':native?['bundleId'] == qaBundleId && native?['pid'] == pid,
      'events':events,'intro':intro,'frames':frames,'overflow':overflow,'ranges':ranges,
      'frameCount':frameCount,'firstVsyncUs':firstVsyncUs,'lastVsyncUs':lastVsyncUs,
      'limits':{'events':eventLimit,'intro':introLimit,'frames':frameLimit},
      'interpretation':'FrameTiming timestamp origin differs from Dart/native clocks; calibrate request-response brackets. Inactive or missing timing callbacks alone do not prove rendering suppression. Framework ready is not raster/compositor completion.',
    }),flush:true);
  }
}
'''
DIAGNOSTIC_NATIVE = r'''// QA only: passive bounded native notifications; no activation/input/timer.
private final class StartupQaNativeDiagnostics {
  private weak var window: NSWindow?
  private var observers: [NSObjectProtocol] = []
  private var events: [[String: Any]] = []
  private var count = 0
  private var overflow = 0
  private var closed = false
  private var firstUptime: Double?
  private var lastUptime: Double?
  init(_ window: NSWindow) {
    self.window = window
    record("installed")
    let center = NotificationCenter.default
    for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification,
                 NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
                 NSWindow.didChangeOcclusionStateNotification] {
      observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
        guard let self = self else { return }
        if let observed = notification.object as? NSWindow, observed !== self.window { return }
        self.record(notification.name.rawValue)
      })
    }
    for name in [NSApplication.willTerminateNotification, NSWindow.willCloseNotification] {
      observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
        guard let self = self else { return }
        if let observed = notification.object as? NSWindow, observed !== self.window { return }
        self.record(notification.name.rawValue); self.close()
      })
    }
  }
  private func record(_ name: String) {
    guard !closed else { return }
    count += 1
    let uptime = ProcessInfo.processInfo.systemUptime
    firstUptime = firstUptime ?? uptime; lastUptime = uptime
    guard events.count < 128 else { overflow += 1; return }
    events.append(["event":name, "utcUs":Int64(Date().timeIntervalSince1970 * 1_000_000),
      "uptimeSeconds":uptime, "active":NSApp.isActive, "key":window?.isKeyWindow ?? false,
      "visible":window?.isVisible ?? false,"occlusion":window?.occlusionState.rawValue ?? 0,
      "frontmost":NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"])
  }
  func snapshot(finish: Bool) -> [String: Any] {
    record(finish ? "finish" : "status")
    if finish { close() }
    return ["events":events,"count":count,"overflow":overflow,"limit":128,"closed":closed,
      "firstUptimeSeconds":firstUptime ?? 0,"lastUptimeSeconds":lastUptime ?? 0,
      "utcUs":Int64(Date().timeIntervalSince1970 * 1_000_000),
      "uptimeSeconds":ProcessInfo.processInfo.systemUptime,
      "bundleId":Bundle.main.bundleIdentifier ?? "unknown","pid":ProcessInfo.processInfo.processIdentifier]
  }
  private func close() {
    guard !closed else { return }
    closed = true
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    observers.removeAll()
  }
  deinit { close() }
}
'''
DIAGNOSTIC_CHANNEL = r'''
    let qaNativeDiagnostics = StartupQaNativeDiagnostics(self)
    let qaDiagnosticChannel = FlutterMethodChannel(name: "mbsketch.startupqa.diagnostics", binaryMessenger: flutterViewController.engine.binaryMessenger)
    qaDiagnosticChannel.setMethodCallHandler { call, result in
      guard call.method == "status" || call.method == "finish" else { result(FlutterMethodNotImplemented); return }
      result(qaNativeDiagnostics.snapshot(finish: call.method == "finish"))
    }
'''

def patch_native_window(original, reference_content_size, intro_diagnostics=False):
    replacements = []
    if reference_content_size:
        replacements.append(('    self.contentViewController = flutterViewController',NATIVE_REFERENCE_CONTROLLER))
    if reference_content_size or intro_diagnostics:
        before = '    RegisterGeneratedPlugins(registry: flutterViewController)'
        adapter = (NATIVE_REFERENCE_ADAPTER if reference_content_size else '') + (DIAGNOSTIC_CHANNEL if intro_diagnostics else '')
        replacements.append((before,adapter+'\n'+before))
    if intro_diagnostics:
        before = 'class MainFlutterWindow: NSWindow {'
        replacements.append((before,DIAGNOSTIC_NATIVE+'\n'+before))
    patched = original
    for before,after in replacements:
        if patched.count(before) != 1:
            raise ValueError('Native QA content-size/diagnostic target missing/ambiguous')
        patched = patched.replace(before,after,1)
    inverse = patched
    for before,after in reversed(replacements): inverse = inverse.replace(after,before,1)
    if inverse != original: raise ValueError('Native QA inverse differs')
    return patched,replacements


def render_gate(bundle_id, source_commit, nonce, reference_content_size=False, intro_diagnostics=False):
    declarations = ''
    if reference_content_size or intro_diagnostics:
        declarations += "import 'package:flutter/services.dart';\n"
    if intro_diagnostics:
        declarations += "import 'dart:async';\nimport 'dart:developer' show Timeline;\nimport 'dart:ui' show FrameTiming, FramePhase;\nimport 'features/startup/presentation/startup/startup_intro_cubit.dart';\nimport 'features/startup/presentation/startup/startup_cubit.dart';\n"
    if reference_content_size: declarations += VIEWPORT_HELPER
    if intro_diagnostics: declarations += DIAGNOSTIC_DART
    return (GATE.replace('@BUNDLE@',json.dumps(bundle_id)).replace('@COMMIT@',json.dumps(source_commit))
        .replace('@NONCE@',json.dumps(nonce))
        .replace('@VIEWPORT_DECLARATIONS@',declarations)
        .replace('@GATE_VIEWPORT@', ", 'viewport':await startupQaViewport()" if reference_content_size else ''))


def render_main(container, language, theme, palette, mute, persistent_preferences=False,
                bundle_id=None, source_commit=None, stage_gate=True, reference_content_size=False, intro_diagnostics=False):
    if persistent_preferences and (not re.fullmatch(r'com\.mbsketch\.startupqa\.r[0-9a-f]{12}', bundle_id or '')
            or not re.fullmatch(r'[0-9a-f]{40}', source_commit or '')):
        raise ValueError('Native persistent QA requires exact private bundle and source identity')
    appearance = json.dumps({'mode':theme, 'palette':palette}, separators=(',',':'))
    imports = PERSISTENT_IMPORTS if persistent_preferences else MEMORY_IMPORTS
    setup = PERSISTENT_SETUP if persistent_preferences else MEMORY_SETUP
    return (MAIN.replace('@PREFERENCE_IMPORTS@',imports).replace('@PREFERENCE_SETUP@',setup)
        .replace('@CONTAINER@',json.dumps(str(container)))
        .replace('@LANGUAGE@',json.dumps(language))
        .replace('@APPEARANCE@',json.dumps(appearance))
        .replace('@SOUND@','false' if mute else 'true')
        .replace('@BUNDLE@',json.dumps(bundle_id))
        .replace('@COMMIT@',json.dumps(source_commit))
        .replace('@STAGE_GATE@','true' if stage_gate else 'false')
        .replace('@FRAME_OBSERVER@\n',FRAME_OBSERVER+'\n' if reference_content_size else '')
        .replace('@DIAGNOSTIC_START@\n','  startupQaBeginDiagnostics();\n' if intro_diagnostics else ''))


def patch_application(original, reduce_motion):
    if not reduce_motion:
        return original, []
    before = "          title: 'MBSketch',"
    after = "          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),\n" + before
    if original.count(before) != 1:
        raise ValueError('QA application patch target missing/ambiguous')
    patched = original.replace(before, after, 1)
    if patched.replace(after, before, 1) != original:
        raise ValueError('QA application patch inverse does not match original')
    return patched, [(before, after)]


def patch_editor(original, theme, reduce_motion, stage_gate=True, intro_diagnostics=False, gate_import="../startup_qa_gate.dart"):
    replacements = []
    if stage_gate or intro_diagnostics:
        replacements.append(("import 'dart:async';","import 'dart:async';\nimport '" + gate_import + "';"))
    if intro_diagnostics:
        replacements.extend([
            ('    exitListener = AppLifecycleListener(', '    startupQaAttachIntro(intro, startup);\n    exitListener = AppLifecycleListener('),
            ('    unawaited(intro.close());', '    startupQaCloseDiagnostics();\n    unawaited(intro.close());'),
        ])
    if stage_gate:
        replacements.extend([
            ('      case StartupStage.catalog:\n', '      case StartupStage.catalog:\n        await startupQaGate(() => mounted);\n        if (!mounted) return;\n'),
        ])
    if reduce_motion:
        replacements.append(('          title: \'MBSketch\',', "          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),\n          title: 'MBSketch',"))
    patched = original
    for before, after in replacements:
        if patched.count(before) != 1:
            raise ValueError('QA patch target missing/ambiguous: ' + before)
        patched = patched.replace(before, after)
    inverse = patched
    for before, after in reversed(replacements):
        inverse = inverse.replace(after, before, 1)
    if inverse != original:
        raise ValueError('QA patch inverse does not match original')
    return patched, replacements


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--language', choices=['en', 'ar'], default='en')
    parser.add_argument('--theme', choices=['system', 'light', 'dark'], default='system')
    parser.add_argument('--palette', choices=['reference','classic'], default='reference')
    parser.add_argument('--mute', action='store_true', help='Seed only the isolated opening sound preference as disabled')
    parser.add_argument('--persistent-preferences', action='store_true', help='Keep actual native defaults in the private QA bundle; seed once and retain on same-bundle relaunch')
    parser.add_argument('--reduce-motion', action='store_true')
    parser.add_argument('--no-stage-gate', action='store_true', help='Use actual finite startup timing without the QA catalog wait; no artificial fast-ready override')
    parser.add_argument('--reference-content-size', action='store_true', help='QA-only exact 1672x941 backing-pixel content request; observe native and Flutter sizes before comparison, never rescale')
    parser.add_argument('--intro-diagnostics', action='store_true', help='Passive bounded startup/native/frame observations; no focus/activation or timing policy changes')
    parser.add_argument('--build', action='store_true')
    args = parser.parse_args()
    if subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True).strip():
        raise SystemExit('Freeze candidate inputs in a clean commit before preparation.')
    out = args.output.resolve()
    common = Path(subprocess.check_output(['git', 'rev-parse', '--git-common-dir'], cwd=ROOT, text=True).strip())
    if not common.is_absolute():
        common = (ROOT / common).resolve()
    if out.exists() or any(out == r or r in out.parents or out in r.parents for r in [ROOT, common.parent]):
        raise SystemExit('Fresh external QA directory required; preserve previous attempts.')
    out.mkdir(parents=True)
    commit = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    archive = out / 'source.tar'
    subprocess.run(['git', 'archive', '-o', str(archive), commit, 'lib', 'assets', 'macos', 'third_party', 'pubspec.yaml', 'pubspec.lock'], cwd=ROOT, check=True)
    source = out / 'source'
    source.mkdir()
    with tarfile.open(archive) as tar:
        for item in tar.getmembers():
            dest = (source / item.name).resolve()
            if source not in dest.parents or not (item.isfile() or item.isdir()):
                raise ValueError('Unsafe archive member')
        tar.extractall(source)
    inputs = {str(p.relative_to(source)): sha(p) for p in source.rglob('*') if p.is_file()}
    bid = 'com.mbsketch.startupqa.r' + uuid.uuid4().hex[:12]
    container = Path.home() / 'Library/Containers' / bid / 'Data'
    if container.parent.exists():
        raise ValueError('Fresh QA container already exists')
    config = source / 'macos/Runner/Configs/AppInfo.xcconfig'
    config.write_text(config.read_text().replace('PRODUCT_NAME = MBSketch', 'PRODUCT_NAME = StartupQA').replace('PRODUCT_BUNDLE_IDENTIFIER = com.mbsketch.app', 'PRODUCT_BUNDLE_IDENTIFIER = ' + bid))
    shutil.copyfile(ROOT / 'tool/qa/focus_qa_paths.dart', source / 'lib/focus_qa_paths.dart')
    nonce = uuid.uuid4().hex + uuid.uuid4().hex
    (source / 'lib/startup_qa_gate.dart').write_text(adapt_dart_template(source, render_gate(bid,commit,nonce,args.reference_content_size,args.intro_diagnostics)))
    layout = detect_source_layout(source)
    entry = render_main(container,args.language,args.theme,args.palette,args.mute,args.persistent_preferences,bid,commit,not args.no_stage_gate,args.reference_content_size,args.intro_diagnostics)
    (source / 'lib/main.dart').write_text(adapt_dart_template(source, entry))
    editor = layout.editor
    original = editor.read_text()
    gate_import = Path(os.path.relpath(source / 'lib/startup_qa_gate.dart', editor.parent)).as_posix()
    patched, replacements = patch_editor(original, args.theme, args.reduce_motion if layout.legacy else False, not args.no_stage_gate,args.intro_diagnostics, gate_import)
    editor.write_text(patched)
    application_replacements = []
    if not layout.legacy:
        application = source / 'lib/app/bootstrap/mbsketch_app.dart'
        patched_application, application_replacements = patch_application(application.read_text(), args.reduce_motion)
        application.write_text(patched_application)
    native = source/'macos/Runner/MainFlutterWindow.swift'
    native_original = native.read_text()
    native_patched, native_replacements = patch_native_window(native_original,args.reference_content_size,args.intro_diagnostics)
    native.write_text(native_patched)
    allowed = ['lib/main.dart', layout.editor_relative.as_posix(), 'macos/Runner/Configs/AppInfo.xcconfig']
    if application_replacements:
        allowed.append('lib/app/bootstrap/mbsketch_app.dart')
    if args.reference_content_size or args.intro_diagnostics:
        allowed.append('macos/Runner/MainFlutterWindow.swift')
    for name, expected in inputs.items():
        if name not in allowed and sha(source / name) != expected:
            raise ValueError('Unexpected production mutation: ' + name)
    record = {'status':'source-prepared-no-build-no-launch-runtime-unverified', 'sourceCommit':commit,
        'toolSha256':sha(Path(__file__)), 'sourceArchiveSha256':sha(archive), 'source':str(source),
        'bundleId':bid, 'controlNonce':nonce, 'appName':'StartupQA', 'expectedContainer':str(container),
        'productionInputs':inputs, 'allowedQaChanges':allowed,
        'exactReplacements':replacements, 'applicationExactReplacements':application_replacements, 'editorInverseMatchesOriginal':True,
        'generatedQaInputs':{name:sha(source/name) for name in ['lib/main.dart','lib/focus_qa_paths.dart','lib/startup_qa_gate.dart']},
        'language':args.language, 'theme':args.theme, 'palette':args.palette, 'startupSoundEnabled':not args.mute, 'reducedMotion':args.reduce_motion,
        'stageGateEnabled':not args.no_stage_gate,
        'readiness':'Actual gate ready-stage.json after first frame when enabled; with --no-stage-gate, entry-prepared is not ready and the actual finite startup/transition must be observed. Preparation/build alone proves no UI readiness.',
        'controlProtocol':'Atomic proceed/fail JSON with true action plus exact bundleId/sourceCommit/nonce/pid/attempt copied from ready-stage; stale/malformed rejected; deadline180sec per attempt; not a production timeout.',
        'nativeHostUnchangedExceptIdentity':not (args.reference_content_size or args.intro_diagnostics),
        'introDiagnostics':{'enabled':args.intro_diagnostics,'limits':{'nativeEvents':128,'dartEvents':128,'introSamples':64,'frameTimings':2048},'output':'intro-diagnostics.json','policy':'Passive bounded buffers with overflow/range counters; snapshot at readyPresented or Stateclose, detach first. Framework readiness is not raster/compositor proof. No timer, activation, forced frame or per-frame file writes.'},
        'referenceContentSize':{'requestedPhysicalWidth':1672,'requestedPhysicalHeight':941,'rule':'reference-only public parent controller retains original FVC/view as fixed child; derive child size from actual backingScaleFactor, report rounded outer host separately, require actual child backing and Flutter agreement; crop exact child screen rect, never rescale','acceptanceScope':'Exact reference visual capture only; not keyboard/responsive/performance/audio acceptance'} if args.reference_content_size else None,
        'nativeExactReplacements':native_replacements,'nativeWindowInverseMatchesOriginal':True,
        'comparisonRequires':'When referenceContentSize enabled, first-frame-viewport.json and current gated viewport.referenceContentMatch must be true for actual fixed child plus capture size1672x941; rounded outer host is recorded separately and is not the reference viewport; native preparation is not proof.', 'applicationLaunched':False,
        'preferencesMode':'private-native-persistent' if args.persistent_preferences else 'isolated-in-memory',
        'preferencesDomain':bid if args.persistent_preferences else None,
        'nativePreferencesSourceAudit':native_preferences_source_audit(ROOT) if args.persistent_preferences else None,
        'expectedPreferencesPlist':str(container/'Library/Preferences'/(bid+'.plist')) if args.persistent_preferences else None,
        'persistenceVerificationSteps':['First launch: native readback seededThisLaunch=true; inspect actual backend and private domain evidence.', 'Change mode/palette/mute through actual UI; await save completion and no failure notice.', 'Quit only this QA app normally, preserve same signed bundle/container, launch again in a different PID.', 'Require seededThisLaunch=false plus exact chosen values read before runApp and first frame; verify private plist/domain without touching user application.', 'Do not call prepare again to prove restore: a fresh bundle creates a different domain. Never clear defaults/sentinel.'] if args.persistent_preferences else [],
        'catalogVersion':json.loads((source/'assets/releases/history.json').read_text())[0]['version'],
        'expectedReleaseEntitlements':plistlib.loads((source/'macos/Runner/Release.entitlements').read_bytes()),
        'preparedModifiedInputs':{name:sha(source/name) for name in allowed}}
    (out/'prepared.json').write_text(json.dumps(record,indent=2)+'\n')
    if args.build:
        for label, cmd in [('pub',['flutter','pub','get']),('analyze',['flutter','analyze','--no-pub']),('release',['flutter','build','macos','--release','--no-pub'])]:
            with (out/(label+'.log')).open('w') as log:
                subprocess.run(cmd,cwd=source,stdout=log,stderr=subprocess.STDOUT,check=True)
        compiled = source / 'build/macos/Build/Products/Release/StartupQA.app'
        raw = out / 'RawBuild/StartupQA.app'
        app = out / 'Launch/StartupQA.app'
        if args.persistent_preferences:
            resolved = native_preferences_source_audit(source)
            for field in ['dartSourceSha256','swiftSourceSha256']:
                if resolved[field] != record['nativePreferencesSourceAudit'][field]:
                    raise ValueError('Built preferences implementation differs from audited domain binding')
            record['builtNativePreferencesSourceAudit'] = resolved
        raw.parent.mkdir()
        app.parent.mkdir()
        shutil.copytree(compiled, raw, symlinks=True)
        shutil.copytree(raw, app, symlinks=True)
        raw_inventory = inventory(raw)
        if raw_inventory != inventory(compiled):
            raise ValueError('Raw preservation copy differs before signing')
        (out/'raw-artifact-inventory.json').write_text(json.dumps(raw_inventory,indent=2)+'\n')
        with (out/'signature.log').open('w') as log:
            subprocess.run(['codesign','--force','--sign','-','--entitlements',str(source/'macos/Runner/Release.entitlements'),str(app)],stdout=log,stderr=subprocess.STDOUT,check=True)
            subprocess.run(['codesign','--verify','--deep','--strict',str(app)],stdout=log,stderr=subprocess.STDOUT,check=True)
        signed = subprocess.run(['codesign','-d','--entitlements',':-',str(app)],capture_output=True,check=True)
        (out/'entitlements.log').write_bytes(signed.stdout+signed.stderr)
        entitlements = plistlib.loads(signed.stdout[signed.stdout.index(b'<?xml'):])
        if entitlements != plistlib.loads((source/'macos/Runner/Release.entitlements').read_bytes()):
            raise ValueError('QA signing broadened permissions')
        info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
        if info['CFBundleIdentifier'] != bid:
            raise ValueError('QA bundle identity mismatch')
        for name, expected in inputs.items():
            if name not in allowed and sha(source/name) != expected:
                raise ValueError('Input changed during build: '+name)
        if inventory(raw) != raw_inventory or inventory(compiled) != raw_inventory:
            raise ValueError('Raw compiled artifact mutated during QA signing')
        for name, expected in {**record['generatedQaInputs'], **record['preparedModifiedInputs']}.items():
            if sha(source/name) != expected:
                raise ValueError('Generated QA input mutated during build: '+name)
        signed_inventory = inventory(app)
        if signed_inventory['symlinks'] != raw_inventory['symlinks']:
            raise ValueError('QA signing changed artifact links')
        signing_changes = [name for name in set(raw_inventory['files']) | set(signed_inventory['files'])
            if raw_inventory['files'].get(name) != signed_inventory['files'].get(name)]
        if any(name != 'Contents/MacOS/StartupQA' and not name.startswith('Contents/_CodeSignature/') for name in signing_changes):
            raise ValueError('QA outer signing mutated unrelated payload')
        record.update({'status':'built-not-launched-runtime-unverified','rawCompiledBundle':str(compiled),'rawPreservedBundle':str(raw),'rawInventorySha256':sha(out/'raw-artifact-inventory.json'),'signingChangedPaths':sorted(signing_changes),'bundle':str(app), 'version':info['CFBundleShortVersionString'], 'build':info['CFBundleVersion'], 'entitlements':entitlements,
            'aotSha256':sha(app/'Contents/Frameworks/App.framework/Versions/A/App'),
            'artifactInventory':inventory(app)})
        (out/'prepared.json').write_text(json.dumps(record,indent=2)+'\n')
    print(json.dumps({'prepared':str(out/'prepared.json'),'built':args.build,'launched':False}))


if __name__ == '__main__':
    main()

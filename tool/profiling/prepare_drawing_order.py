"""Prepare frozen drawing-order Profile inputs; never launch or activate a window. Build requires --build."""
import argparse
import hashlib
import json
import plistlib
from pathlib import Path
import shutil
import subprocess
import tarfile
import uuid

from qa_source_layout import detect_source_layout, adapt_dart_template

ROOT = Path(__file__).resolve().parents[2]

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

DRAFT_BODY = r'''
  final original = window.editor.state.project;
  final List<Graphic> graphics = window.editor.state.scene.graphics;
  final byId = {for (final graphic in graphics) graphic.id:graphic};
  final frames = Frames(budget);
  WidgetsBinding.instance.addTimingsCallback(frames.add);
  final watch = Stopwatch()..start();
  var choicesRequested = 0, choicesAccepted = 0, groupDuplicates = 0;
  try {
    window.beginDrawingOrder(DrawingOrderScope.scene);
    final groupMember = graphics.firstWhere((g) => g.groupId != null && g.visible,
      orElse: () => throw StateError('QA fixture must contain a visible group'));
    final targets = [groupMember, ...graphics.reversed.where((g) => g.id != groupMember.id)].take(100);
    for (final graphic in targets) {
      choicesRequested++;
      final before = window.drawingOrder.state.choices.length;
      window.drawingOrder.choose(graphic.id);
      if (window.drawingOrder.state.choices.length == before && graphic.groupId != null) {
        groupDuplicates++;
      }
      await tester.pump(const Duration(milliseconds:16));
    }
    expect(identical(window.editor.state.project, original), isTrue);
    final DrawingOrderState request = window.drawingOrder.state;
    choicesAccepted = request.choices.length;
    for (final id in request.choices) {
      final group = byId[id]?.groupId;
      if (group != null) {
        final members = graphics.where((g) => g.groupId == group && g.visible).map((g) => g.id).toList();
        final result = request.resultIds.where((id) => members.contains(id)).toList();
        expect(result, members);
      }
    }
    await window.previewDrawingOrder();
    expect(window.preview, isTrue, reason: 'Draft preview must actually start');
    expect(window.previewPlan, isNotNull, reason: 'Started draft preview must own a temporary plan');
    final ProjectPlan previewPlan = window.previewPlan;
    final previewSegment = previewPlan.segments.firstWhere((segment) => segment.plan.scene.id == request.sceneId);
    final visibleResult = request.resultIds.where((id) => byId[id]?.visible == true).toList();
    expect(previewSegment.plan.graphics.map((graphicPlan) => graphicPlan.graphic.id).toList(), visibleResult);
    expect(previewSegment.plan.scene.graphics.map((graphic) => graphic.id).toList(), request.resultIds);
    expect(identical(previewPlan, window.editor.state.plan), isFalse,
      reason: 'Draft preview must not use the committed plan');
    await tester.pump(const Duration(milliseconds:300));
    expect(window.preview, isTrue);
    expect(identical(window.editor.state.project, original), isTrue);
    window.stop();
    window.cancelDrawingOrder();
    await tester.pump(const Duration(milliseconds:100));
    expect(identical(window.editor.state.project, original), isTrue);
    window.beginDrawingOrder(DrawingOrderScope.scene);
    window.drawingOrder.choose(graphics.last.id);
    final expected = window.drawingOrder.state.resultIds;
    window.applyDrawingOrder();
    await pumpUntil(tester, () => !window.editor.state.busy);
    expect(window.editor.state.scene.graphics.map((g) => g.id).toList(), expected);
    window.editor.undo();
    await pumpUntil(tester, () => !window.editor.state.busy);
    expect(window.editor.state.scene.graphics.map((g) => g.id).toList(), graphics.map((g) => g.id).toList());
  } finally {
    watch.stop();
    frames.endUs = dev.Timeline.now;
    await tester.pump(const Duration(milliseconds:300));
    WidgetsBinding.instance.removeTimingsCallback(frames.add);
  }
  if (frames.count == 0) throw StateError('No draft frames; invalid sample');
  emit('draft', {'load':load,'cycle':cycle,'choicesRequested':choicesRequested,'acceptedUniqueUnits':choicesAccepted,'ignoredGroupMemberClicks':groupDuplicates,
    'elapsedMs':watch.elapsedMicroseconds/1000,...frames.json()});
'''

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ref', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--draft', action='store_true', help='Candidate-only draft scenario; separate from common comparison')
    parser.add_argument('--build', action='store_true', help='Explicitly compile the prepared frozen inputs; never launches')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists() or ROOT in output.parents or output in ROOT.parents:
        raise ValueError('Fresh external QA output required')
    commit = subprocess.check_output(['git', 'rev-parse', args.ref], cwd=ROOT, text=True).strip()
    output.mkdir(parents=True)
    archive = output / 'source.tar'
    subprocess.run(['git', 'archive', '-o', str(archive), commit, 'lib', 'assets', 'macos', 'third_party', 'pubspec.yaml', 'pubspec.lock'], cwd=ROOT, check=True)
    source = output / 'source'
    source.mkdir()
    with tarfile.open(archive) as tar:
        for item in tar.getmembers():
            if source not in (source/item.name).resolve().parents or not (item.isfile() or item.isdir()):
                raise ValueError('Unsafe source archive')
        tar.extractall(source)
    inputs = {str(p.relative_to(source)):sha(p) for p in source.rglob('*') if p.is_file()}
    bundle_id = 'com.mbsketch.layerprofile.r' + uuid.uuid4().hex[:12]
    start_route = str(uuid.uuid4())
    start_nonce = uuid.uuid4().hex + uuid.uuid4().hex
    container = Path.home()/'Library/Containers'/bundle_id/'Data'
    if container.parent.exists():
        raise ValueError('Existing container')
    config = source/'macos/Runner/Configs/AppInfo.xcconfig'
    config.write_text(config.read_text().replace('PRODUCT_NAME = MBSketch', 'PRODUCT_NAME = LayerProfileQA').replace('PRODUCT_BUNDLE_IDENTIFIER = com.mbsketch.app', 'PRODUCT_BUNDLE_IDENTIFIER = '+bundle_id))
    pub = source/'pubspec.yaml'
    pub.write_text(pub.read_text().replace('dev_dependencies:\n','dev_dependencies:\n  integration_test:\n    sdk: flutter\n',1).replace('  assets:\n','  assets:\n    - qa_inputs/\n',1))
    (source/'qa_inputs').mkdir()
    shutil.copyfile(args.project,source/'qa_inputs/layers.mbsketch')
    shutil.copyfile(ROOT/'tool/qa/focus_qa_paths.dart',source/'lib/focus_qa_paths.dart')
    layout = detect_source_layout(source)
    template = (ROOT/'tool/profiling/drawing_order.dart.template').read_text()
    (source/'lib/main.dart').write_text(adapt_dart_template(source, template.replace('@START_ROUTE@',json.dumps(start_route)).replace('@START_NONCE@',json.dumps(start_nonce)).replace('@BUNDLE@',json.dumps(bundle_id)).replace('@CONTAINER@',json.dumps(str(container))).replace('@COMMIT@',commit).replace('@DRAFT@',str(args.draft).lower()).replace('@DRAFT_IMPORT@', "import 'features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';\nimport 'core/rendering/timeline.dart';" if args.draft else '').replace('@DRAFT_BODY@', DRAFT_BODY if args.draft else 'throw StateError("Draft scenario absent from baseline");')))
    native = source/'macos/Runner/MainFlutterWindow.swift'
    native.write_text(native.read_text().replace('RegisterGeneratedPlugins(registry: flutterViewController)', '''RegisterGeneratedPlugins(registry: flutterViewController)
    let activationRequestedAt = ISO8601DateFormatter().string(from: Date())
    DispatchQueue.main.async { NSApplication.shared.activate(ignoringOtherApps: true) }
    let profileChannel = FlutterMethodChannel(name: "mbsketch/layer-profile", binaryMessenger: flutterViewController.engine.binaryMessenger)
    profileChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "status", let window = self else { result(FlutterMethodNotImplemented); return }
      let screen = window.screen
      result(["activationRequestedAt": activationRequestedAt, "activationRequestCount": 1, "active": NSApplication.shared.isActive, "key": window.isKeyWindow,
              "width": window.contentView?.bounds.width ?? 0,
              "height": window.contentView?.bounds.height ?? 0,
              "dpr": window.backingScaleFactor,
              "maxFps": screen?.maximumFramesPerSecond ?? 60,
              "screen": screen?.localizedName ?? "unknown",
              "thermal": ProcessInfo.processInfo.thermalState.rawValue])
    }'''))
    editor = layout.editor
    original_editor = editor.read_text()
    marker = '  final selectionDrag = SelectionDrag();'
    assert original_editor.count(marker) == 1
    capture_field = '\n  final qaCleanupFutures = <Future<void>>[];'
    instrumented = original_editor.replace(marker, marker + capture_field)
    replacements = {
        '    audio.dispose();': '    qaCleanupFutures.add(audio.dispose());',
        '    unawaited(startupAudio.dispose());': '    final startupCleanup = startupAudio.dispose();\n    qaCleanupFutures.add(startupCleanup);\n    unawaited(startupCleanup);',
        '    art.dispose();': '    qaCleanupFutures.add(art.dispose());',
    }
    if '    drawingOrder.close();' in original_editor:
        replacements['    drawingOrder.close();'] = '    qaCleanupFutures.add(drawingOrder.close());'
    if args.draft and '    drawingOrder.close();' not in original_editor:
        raise ValueError('Draft scenario requires a frozen candidate with DrawingOrderCubit')
    for original, changed in replacements.items():
        assert instrumented.count(original) == 1, original
        instrumented = instrumented.replace(original, changed)
    inverse = instrumented.replace(capture_field, '')
    for original, changed in replacements.items(): inverse = inverse.replace(changed, original)
    assert inverse == original_editor, 'QA teardown changed production behavior'
    editor.write_text(instrumented)
    allowed = {'lib/main.dart',layout.editor_relative.as_posix(),'pubspec.yaml','pubspec.lock','macos/Runner/Configs/AppInfo.xcconfig','macos/Runner/MainFlutterWindow.swift'}
    for name, value in inputs.items():
        if name not in allowed and sha(source/name) != value:
            raise ValueError('Unexpected production mutation: '+name)
    preparation = {'sourceCommit':commit,'archiveSha256':sha(archive),
                   'fixtureSha256':sha(args.project),'templateSha256':sha(ROOT/'tool/profiling/drawing_order.dart.template'),
                   'preparerSha256':sha(Path(__file__)),
                   'generatedMainSha256':sha(source/'lib/main.dart'),
                   'startRoute':start_route,'startNonce':start_nonce,'startSenderSha256':sha(ROOT/'tool/profiling/send_drawing_order_start.py'),'bundleId':bundle_id,'container':str(container),'source':str(source),
                   'draftOnly':args.draft,'cleanupFutureCount':len(replacements),
                   'allowedQaChanges':sorted(allowed),'status':'source-prepared-not-built-not-launched',
                   'inputs':inputs,
                   'protocol':{'fixtureRetained':True,'smallGraphics':20,'largeGraphics':300,
                               'cyclesPerLoad':3,'foregroundGuardMs':200,'rssSamplerMs':100,
                               'initialActivationOnly':True}}
    (output/'source-prepared.json').write_text(json.dumps(preparation,indent=2)+'\n')
    if not args.build:
        print(json.dumps({'output':str(output),'status':preparation['status']}))
        return
    prepared_inputs = {}
    for label, command in [('pub',['flutter','pub','get']),('analyze',['flutter','analyze','--no-pub']),('profile',['flutter','build','macos','--profile','--no-pub'])]:
        with (output/(label+'.log')).open('w') as log:
            subprocess.run(command,cwd=source,stdout=log,stderr=subprocess.STDOUT,check=True)
        if label == 'pub':
            prepared_inputs = {str(p.relative_to(source)):sha(p) for p in source.rglob('*') if p.is_file() and not any(part in ('build','.dart_tool','Pods','ephemeral') for part in p.relative_to(source).parts)}
    for name, value in inputs.items():
        if name not in allowed and sha(source/name) != value:
            raise ValueError('Production inputs changed during build: '+name)
    for name, value in prepared_inputs.items():
        if sha(source/name) != value:
            raise ValueError('Prepared source changed during build: '+name)
    app = source/'build/macos/Build/Products/Profile/LayerProfileQA.app'
    compiled_app = app
    launch = output/'Launch'
    launch.mkdir()
    shutil.copytree(app, launch/'LayerProfileQA.app', symlinks=True)
    app = launch/'LayerProfileQA.app'
    bundle_info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
    if bundle_info.get('CFBundleIdentifier') != bundle_id:
        raise ValueError('Built Profile bundle identity differs from private QA container')
    with (output/'signature.log').open('w') as log:
        subprocess.run(['codesign','--verify','--deep','--strict',str(app)],stdout=log,stderr=subprocess.STDOUT,check=True)
    signature = subprocess.run(['codesign','--display','--entitlements',':-',str(app)],capture_output=True,check=True)
    (output/'profile-entitlements.log').write_bytes(signature.stdout+signature.stderr)
    manifest = {'compiledBundle':str(compiled_app),'sourceCommit':commit,'archiveSha256':sha(archive),'fixtureSha256':sha(args.project),'templateSha256':sha(ROOT/'tool/profiling/drawing_order.dart.template'),
                   'preparerSha256':sha(Path(__file__)),
                   'generatedMainSha256':sha(source/'lib/main.dart'),'aotSha256':sha(app/'Contents/Frameworks/App.framework/Versions/A/App'),'startRoute':start_route,'startNonce':start_nonce,'startSenderSha256':sha(ROOT/'tool/profiling/send_drawing_order_start.py'),'bundleId':bundle_id,'container':str(container),'bundle':str(app),'source':str(source),'draftOnly':args.draft,'cleanupFutureCount':len(replacements),'allowedQaChanges':sorted(allowed),'status':'prepared-not-launched','inputs':inputs}
    (output/'prepared.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(json.dumps({'output':str(output),'bundle':str(app)}))

if __name__ == '__main__':
    main()

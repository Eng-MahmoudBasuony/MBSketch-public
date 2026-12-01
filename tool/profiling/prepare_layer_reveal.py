"""Prepare frozen isolated Profile inputs; never launch or activate a window."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tarfile
import uuid

from qa_source_layout import detect_source_layout, adapt_dart_template

ROOT = Path(__file__).resolve().parents[2]

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ref', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--auto-only', action='store_true')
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
    template = (ROOT/'tool/profiling/layer_reveal.dart.template').read_text()
    (source/'lib/main.dart').write_text(adapt_dart_template(source, template.replace('@CONTAINER@',json.dumps(str(container))).replace('@COMMIT@',commit).replace('@AUTO@',str(args.auto_only).lower())))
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
    manifest = {'compiledBundle':str(compiled_app),'sourceCommit':commit,'archiveSha256':sha(archive),'fixtureSha256':sha(args.project),'templateSha256':sha(ROOT/'tool/profiling/layer_reveal.dart.template'),'aotSha256':sha(app/'Contents/Frameworks/App.framework/Versions/A/App'),'bundleId':bundle_id,'container':str(container),'bundle':str(app),'source':str(source),'autoOnly':args.auto_only,'allowedQaChanges':sorted(allowed),'status':'prepared-not-launched','inputs':inputs}
    (output/'prepared.json').write_text(json.dumps(manifest,indent=2)+'\n')
    print(json.dumps({'output':str(output),'bundle':str(app)}))

if __name__ == '__main__':
    main()

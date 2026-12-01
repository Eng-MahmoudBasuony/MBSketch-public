"""Prepare isolated Release from a clean candidate; never launch or activate it."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tarfile
import uuid

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))
from tool.profiling.qa_source_layout import adapt_dart_template, write_qa_template

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def prepare_resize_route(source, output, bundle_id, container):
    """Install the existing file-request transport in an isolated native host.

    Preparation is not readiness: the built host must emit ready.json and the
    sender must observe width-observed before a resize can count as successful.
    """
    import re
    if not re.fullmatch(r'com\.mbsketch\.focusqa\.focusResizeQa\.r[0-9a-f]{12}', bundle_id):
        raise ValueError('Resize requires the existing sender private identity')
    expected_container = Path.home() / 'Library/Containers' / bundle_id / 'Data'
    if container != expected_container:
        raise ValueError('Resize container does not match the private bundle')
    route_id = str(uuid.uuid4())
    template_path = ROOT / 'tool/profiling/text_focus_qa_app_delegate.swift.template'
    template = template_path.read_text()
    if template.count('__QA_ROUTE_ID__') != 1:
        raise ValueError('Expected one route identity placeholder')
    delegate = source / 'macos/Runner/AppDelegate.swift'
    original = delegate.read_text()
    dock_marker = 'enum MBSketchDockIcon {'
    if original.count(dock_marker) != 1:
        raise ValueError('Preserve the existing shared Dock icon implementation')
    # MainFlutterWindow still calls the existing shared icon helper. Preserve it
    # verbatim while borrowing the already tested QA-only native delegate.
    dock = original[original.index(dock_marker):]
    delegate.write_text(template.replace('__QA_ROUTE_ID__', route_id) + '\n' + dock)
    sender = output / 'send_text_focus_resize_request.py'
    shutil.copyfile(ROOT / 'tool/profiling/send_text_focus_resize_request.py', sender)
    directory = container / 'Library/Application Support/FocusResizeQA' / route_id
    return {
        'bundleIdentifier': bundle_id, 'routeID': route_id,
        'commandDirectory': str(directory), 'commandTool': str(sender),
        'resizeTemplateSha256': sha(template_path),
        'resizeSenderSha256': sha(sender),
        'resizeTransport': 'atomic JSON; 560 or 1360; preserve content height; no input or focus requests',
        'resizeReadiness': 'prepared only; actual native ready.json and width-observed remain required',
    }

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--app-name', default='FocusSelectionQA')
    parser.add_argument('--resize-route', action='store_true', help='Install the existing QA-only native file resize route; never launches or requests focus')
    args = parser.parse_args()
    if subprocess.check_output(['git', 'status', '--porcelain'], cwd=ROOT, text=True).strip():
        raise SystemExit('Freeze all candidate inputs in a clean commit first.')
    if not args.app_name.isascii() or not args.app_name.isalnum() or not args.app_name[0].isalpha():
        raise ValueError('Use an ASCII alphanumeric QA app name')
    out = args.output.resolve()
    common_git = Path(subprocess.check_output(['git', 'rev-parse', '--git-common-dir'], cwd=ROOT, text=True).strip())
    if not common_git.is_absolute():
        common_git = (ROOT / common_git).resolve()
    primary = common_git.parent
    if any(out == root or root in out.parents or out in root.parents for root in [ROOT, primary]):
        raise SystemExit('Use a fresh external QA directory outside source/workspace.')
    if out.exists():
        raise SystemExit('Preserve earlier attempts; output must be fresh.')
    project = args.project.resolve()
    if not project.is_file():
        raise SystemExit('A generated QA project is required.')
    out.mkdir(parents=True)
    commit = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    archive = out / 'source.tar'
    subprocess.run(['git', 'archive', '-o', str(archive), commit, 'lib', 'assets', 'macos', 'third_party', 'pubspec.yaml', 'pubspec.lock'], cwd=ROOT, check=True)
    source = out / 'source'
    source.mkdir()
    with tarfile.open(archive) as tar:
        for entry in tar.getmembers():
            dest = (source / entry.name).resolve()
            if source not in dest.parents or not (entry.isfile() or entry.isdir()):
                raise ValueError('Unsafe archive member')
        tar.extractall(source)
    production = {str(p.relative_to(source)): sha(p) for p in source.rglob('*') if p.is_file()}
    inputs = source / 'qa_inputs'
    inputs.mkdir()
    shutil.copyfile(project, inputs / 'multi-focus.mbsketch')
    pubspec = source / 'pubspec.yaml'
    pubspec.write_text(pubspec.read_text().replace('  assets:\n', '  assets:\n    - qa_inputs/\n', 1))
    bundle_prefix = 'com.mbsketch.focusqa.focusResizeQa.r' if args.resize_route else 'com.mbsketch.focusselectionqa.r'
    bundle_id = bundle_prefix + uuid.uuid4().hex[:12]
    config = source / 'macos/Runner/Configs/AppInfo.xcconfig'
    host_names = ['Runner/AppDelegate.swift', 'Runner/MainFlutterWindow.swift', 'Runner/Release.entitlements', 'Runner/DebugProfile.entitlements', 'Runner/Base.lproj/MainMenu.xib', 'Runner.xcodeproj/project.pbxproj']
    native_host = {name: sha(source / 'macos' / name) for name in host_names}
    config.write_text(config.read_text().replace('PRODUCT_NAME = MBSketch', 'PRODUCT_NAME = ' + args.app_name).replace('PRODUCT_BUNDLE_IDENTIFIER = com.mbsketch.app', 'PRODUCT_BUNDLE_IDENTIFIER = ' + bundle_id))
    shutil.copyfile(ROOT / 'tool/qa/focus_qa_paths.dart', source / 'lib/focus_qa_paths.dart')
    write_qa_template(ROOT / 'tool/profiling/combined_qa_logged_missing_codex.dart.template', source / 'lib/focus_qa_guard.dart', source)
    container = Path.home() / 'Library/Containers' / bundle_id / 'Data'
    if container.parent.exists():
        raise ValueError('Fresh QA container already exists')
    resize_manifest = prepare_resize_route(source, out, bundle_id, container) if args.resize_route else {}
    prepared_native_host = {name: sha(source / 'macos' / name) for name in host_names}
    paths_source = source / 'lib/focus_qa_paths.dart'
    main_source = r'''// QA-only application; optional native resize host is recorded in manifest.
// No focus or editor input actions injected.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'core/document/domain/project.dart';
import 'features/project_files/data/project_store.dart';
import 'app/bootstrap/mbsketch_app.dart';
import 'focus_qa_paths.dart';
import 'focus_qa_guard.dart';
Future<void> main() => runCombinedQaWithoutCodex((host) async {
  WidgetsFlutterBinding.ensureInitialized();
  final paths = await installCombinedQaPaths(@CONTAINER@);
  host.attachAudit(paths.support);
  await host.preflight('focus-qa-startup');
  SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
  final project = DoodleProject.decode(await rootBundle.loadString('qa_inputs/multi-focus.mbsketch'));
  await ProjectStore().writeRecentProjects([project, DoodleProject(title: 'Empty QA project')]);
  await File('${paths.support}/multi-focus.mbsketch').writeAsString(project.encode());
  runApp(const MBSketchApp());
  var ticks = 0;
  Timer.periodic(const Duration(milliseconds: 200), (timer) {
    dynamic window;
    void visit(Element element) {
      if (element is StatefulElement && element.widget is EditorWindow) window = element.state;
      element.visitChildren(visit);
    }
    final root = WidgetsBinding.instance.rootElement;
    if (root != null) visit(root);
    if (window != null && window.ready == true && !window.editor.state.busy && window.editor.state.error == null && identical(window.editor.state.plan?.project, window.editor.state.project)) {
      timer.cancel();
      File('${paths.support}/ready.json').writeAsStringSync(jsonEncode({'epochUs':DateTime.now().toUtc().microsecondsSinceEpoch, 'phase':'launcher-ready-not-project-open', 'support':paths.support, 'pid':pid, 'bundleId':'@BUNDLE@', 'sourceCommit':'@COMMIT@'}));
      stdout.writeln('FOCUS_SELECTION_QA_READY ${paths.support}');
    } else if (++ticks >= 150) {
      timer.cancel();
      stderr.writeln('FOCUS_SELECTION_QA_NOT_READY: preserve attempt; do not infer UI success');
    }
  });
});
'''.replace('@CONTAINER@', json.dumps(str(container))).replace('@BUNDLE@', bundle_id).replace('@COMMIT@', commit)
    (source / 'lib/main.dart').write_text(adapt_dart_template(source, main_source))
    for name, command in [('pub.log', ['flutter', 'pub', 'get']), ('analyze.log', ['flutter', 'analyze', '--no-pub']), ('release.log', ['flutter', 'build', 'macos', '--release', '--no-pub'])]:
        with (out / name).open('w') as log:
            subprocess.run(command, cwd=source, stdout=log, stderr=subprocess.STDOUT, check=True)
    app = source / ('build/macos/Build/Products/Release/' + args.app_name + '.app')
    # Xcode may inject get-task-allow into a locally built Release. Sign the
    # isolated QA artifact with exactly the checked-in Release entitlements;
    # never broaden permissions or alter the user's installed application.
    before_signature = subprocess.run(['codesign', '--display', '--entitlements', ':-', str(app)], capture_output=True, check=True)
    (out / 'xcode-entitlements.log').write_bytes(before_signature.stdout + before_signature.stderr)
    with (out / 'canonical-signature.log').open('w') as log:
        subprocess.run(['codesign', '--force', '--sign', '-', '--entitlements', str(source / 'macos/Runner/Release.entitlements'), str(app)], stdout=log, stderr=subprocess.STDOUT, check=True)
    with (out / 'signature.log').open('w') as log:
        subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], stdout=log, stderr=subprocess.STDOUT, check=True)
    signed = subprocess.run(['codesign', '--display', '--entitlements', ':-', str(app)], capture_output=True, check=True)
    (out / 'entitlements.log').write_bytes(signed.stdout + signed.stderr)
    entitlements = plistlib.loads(signed.stdout[signed.stdout.index(b'<?xml'):])
    expected = plistlib.loads((ROOT / 'macos/Runner/Release.entitlements').read_bytes())
    if any(entitlements.get(key) != value for key, value in expected.items()) or set(entitlements) - set(expected) - {'com.apple.security.get-task-allow'} or entitlements.get('com.apple.security.get-task-allow', False):
        raise ValueError('Native entitlements differ')
    if plistlib.loads((app / 'Contents/Info.plist').read_bytes())['CFBundleIdentifier'] != bundle_id:
        raise ValueError('Isolation identity mismatch')
    allowed_changes = {'lib/main.dart', 'pubspec.yaml', 'macos/Runner/Configs/AppInfo.xcconfig'}
    if args.resize_route:
        allowed_changes.add('macos/Runner/AppDelegate.swift')
    for name, expected_sha in production.items():
        if name not in allowed_changes and sha(source / name) != expected_sha:
            raise ValueError(f'Unexpected production input mutation: {name}')
    if {name:sha(source/'macos'/name) for name in host_names} != prepared_native_host:
        raise ValueError('Prepared native host mutated during build')
    (out / 'Info.plist').write_bytes((app / 'Contents/Info.plist').read_bytes())
    manifest = {**resize_manifest, 'preparedNativeHostSha256':prepared_native_host, 'nativeHostSha256':native_host, 'allowedQaChanges':sorted(allowed_changes), 'qaPathsSha256':sha(paths_source), 'qaGuardSha256':sha(source/'lib/focus_qa_guard.dart'), 'artifactSymlinks':{str(p.relative_to(app)):str(p.readlink()) for p in app.rglob('*') if p.is_symlink()}, 'aotSha256':sha(app/'Contents/Frameworks/App.framework/Versions/A/App'), 'status':'prepared; actual readiness and interaction unverified', 'sourceCommit':commit, 'productionInputs':production, 'bundleId':bundle_id, 'bundle':str(app), 'expectedContainer':str(container), 'qaProjectSha256':sha(project), 'qaEntrypointSha256':sha(source/'lib/main.dart'), 'toolSha256':sha(Path(__file__)), 'sourceArchiveSha256':sha(archive), 'entitlements':entitlements, 'artifactFiles':{str(p.relative_to(app)):sha(p) for p in app.rglob('*') if p.is_file()}}
    (out / 'prepared.json').write_text(json.dumps(manifest, indent=2)+'\n')
    print(json.dumps({'prepared':str(out), 'launched':False}))

if __name__ == '__main__':
    main()

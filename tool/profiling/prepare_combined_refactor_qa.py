#!/usr/bin/env python3
"""Freeze accepted HEAD and prepare isolated native Release; never launch an app.

Source/artifact hashes and signing checks prove preparation only. Actual startup,
save dialogs, keyboard/focus and output correctness still require a device lease.
"""
import argparse
import hashlib
import json
import plistlib
import re
from pathlib import Path
import shutil
import subprocess
import tarfile
import uuid

ROOT = Path(__file__).resolve().parents[2]
SOURCE_PATHS = ['lib', 'assets', 'third_party', 'pubspec.yaml', 'pubspec.lock', 'macos']
EXPORT_SHA = '737d63a1b7ab5c7a4a1fe813fe1caf86f1c57be728a1708f07d04247797f15dd'
EXPORT_SOURCE = Path('lib/infrastructure/export_service.dart')
TEXT_SOURCE = Path('lib/presentation/text_editor/text_editor_dialog.dart')
PENDING_TEXT_SHA = '2d6f90e28f67dbf0de83446268408bcfd79d8ae6f697222b0b2ccc5604c505b4'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(argv, cwd, log):
    with log.open('w') as stream:
        subprocess.run(argv, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT,
                       check=True)


def render_historical_entrypoint(template, editor_source):
    declarations = re.findall(r'^class (\w+App) extends StatefulWidget\s*\{', editor_source, re.MULTILINE)
    if len(declarations) != 1 or declarations[0] not in {'MBSketchApp', 'OpenDoodlerApp'}:
        raise ValueError('Unsupported historical application declaration')
    if template.count('@QA_APPLICATION_CLASS@') != 1:
        raise ValueError('Expected one historical application placeholder')
    return template.replace('@QA_APPLICATION_CLASS@', declarations[0])


def historical_guard_bytes(source, expected):
    current = b"import 'package:mbsketch/features/script_studio/data/codex_executable.dart';"
    legacy = b"import 'package:mbsketch/features/script_studio/infrastructure/codex_executable.dart';"
    if source.count(current) + source.count(legacy) != 1:
        raise ValueError('Expected one reviewed guard import')
    candidate = source.replace(current, legacy)
    if hashlib.sha256(candidate).hexdigest() != expected:
        raise ValueError('Historical guard differs from passive proof')
    return candidate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--flutter', type=Path, required=True)
    parser.add_argument('--qa-inputs', type=Path, required=True)
    parser.add_argument('--qa-models', type=Path, required=True)
    parser.add_argument('--source-ref', help='Explicit reviewed source; production hashes must match prior QA artifact')
    parser.add_argument('--guard-proof', type=Path, help='Explicit v2 logged global guard passive proof')
    args = parser.parse_args()
    out = args.output.resolve()
    if out.exists() or out == ROOT or ROOT in out.parents:
        raise ValueError('Use a fresh permanent external QA directory')
    subprocess.run(['git', 'diff', '--quiet', 'HEAD', '--', *SOURCE_PATHS],
                   cwd=ROOT, check=True)
    untracked = subprocess.check_output(
        ['git', 'ls-files', '--others', '--exclude-standard', '--', *SOURCE_PATHS],
        cwd=ROOT, text=True).strip()
    if untracked:
        raise ValueError('Uncommitted production inputs cannot enter accepted QA')
    commit = subprocess.check_output(['git', 'rev-parse', args.source_ref or 'HEAD'], cwd=ROOT,
                                    text=True).strip()
    accepted_ref = 'refs/heads/feature/refactor-integration-20261004'
    accepted_commit = subprocess.check_output(
        ['git', 'rev-parse', accepted_ref], cwd=ROOT, text=True).strip()
    if args.source_ref and commit not in {'415f18f64c73e26bc9fe78f983918fd0a6020281', '720af5f53aa451e05837ae8cb970880e227baa4e'}:
        raise ValueError('Explicit source-ref is not one of the two reviewed QA source refs')
    if commit != accepted_commit and not (args.source_ref and commit == '415f18f64c73e26bc9fe78f983918fd0a6020281'):
        raise ValueError('HEAD is not the independently accepted integration ref')
    proof_dir = ROOT / 'docs/refactoring/measurements/combined-final-inputs-20261004'
    input_proof = json.loads((proof_dir / 'manifest.json').read_text())['sha256']
    model_proof = json.loads((proof_dir / 'output-manifest.json').read_text())['files']
    for name, expected in model_proof.items():
        if sha(args.qa_models / name) != expected['sha256']:
            raise ValueError(f'Model differs from passive proof: {name}')
    for name in ['missing_codex_guard.dart', 'legacy-portable-qa.obap',
                 'valid-shape.svg', 'invalid-svg.svg', 'transparency-valid.svg',
                 'small-blue.jpg', 'approved-writing-pencil.wav', 'approved-narration.m4a']:
        if sha(args.qa_inputs / name) != input_proof[name]['sha256']:
            raise ValueError(f'Input/guard differs from passive proof: {name}')
    guard_source = args.qa_inputs / 'missing_codex_guard.dart'
    guard_proof = None
    if args.guard_proof:
        guard_proof = json.loads(args.guard_proof.read_text())
        guard_source = ROOT / 'tool/profiling/combined_qa_logged_missing_codex.dart.template'
        if guard_proof['version'] != 'global-logged-v2' or guard_proof['exitCode'] != 0 or guard_proof['passed'] != 3 or hashlib.sha256(historical_guard_bytes(guard_source.read_bytes(), guard_proof['guardSha256'])).hexdigest() != guard_proof['guardSha256']:
            raise ValueError('New QA guard differs from explicit successful passive proof')
        raw = Path(guard_proof['rawLog'])
        if sha(raw) != guard_proof['rawSha256'] or 'All tests passed!' not in raw.read_text():
            raise ValueError('Guard passive raw evidence changed')
    out.mkdir(parents=True)
    archive = out / 'accepted-source.tar'
    subprocess.run(['git', 'archive', '--format=tar', '-o', str(archive), commit,
                    *SOURCE_PATHS], cwd=ROOT, check=True)
    source = out / 'source'
    source.mkdir()
    with tarfile.open(archive) as packed:
        # Archive is our own exact Git commit. Validate destinations/links before
        # extraction also on the host's Python3.9 (which has no filter parameter).
        for member in packed.getmembers():
            destination = (source / member.name).resolve()
            if destination != source and source not in destination.parents:
                raise ValueError('Archive path escapes frozen source')
            if member.issym() or member.islnk():
                parent = destination.parent if member.issym() else source
                target = (parent / member.linkname).resolve()
                if target != source and source not in target.parents:
                    raise ValueError('Archive link escapes frozen source')
        packed.extractall(source)
    if sha(source / EXPORT_SOURCE) != EXPORT_SHA:
        raise ValueError('Stable export fingerprint differs')
    if sha(source / TEXT_SOURCE) == PENDING_TEXT_SHA:
        raise ValueError('Unaccepted S1-F1 repair must not enter accepted QA')
    bundle_id = 'com.mbsketch.refactorqa.combined.r' + uuid.uuid4().hex[:12]
    if args.source_ref:
        old = json.loads((ROOT / 'docs/refactoring/measurements/combined-qa-artifact-20261005/prepared.json').read_text())['sourceFiles']
        actual_source = {str(p.relative_to(source)): sha(p) for p in source.rglob('*') if p.is_file()}
        if actual_source != old:
            raise ValueError('Explicit ref production inputs differ from reviewed415f18f artifact')
    runner = out / 'runner'
    run([str(args.flutter), 'create', '--platforms=macos',
         '--project-name=combined_refactor_qa', '--org=com.mbsketch.refactorqa',
         str(runner)], ROOT, out / 'create.log')
    text = (source / 'pubspec.yaml').read_text()
    start = text.index('\nflutter:\n')
    end = text.find('\ndependency_overrides:')
    section = text[start:end if end >= 0 else None]
    if section.count('  assets:\n') != 1:
        raise ValueError('Expected one original assets section')
    section = section.replace('  assets:\n', '  assets:\n    - qa_inputs/\n', 1)
    overrides = text[end:] if end >= 0 else ''
    overrides = overrides.replace('path: third_party/',
                                  f'path: {source}/third_party/')
    (runner / 'pubspec.yaml').write_text(f'''name: combined_refactor_qa
publish_to: none
environment:
  sdk: ^3.13.2
dependencies:
  flutter:
    sdk: flutter
  mbsketch:
    path: {source}
  shared_preferences_platform_interface: ^2.4.2
  path_provider_platform_interface: ^2.1.3
dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
''' + section + overrides)
    shutil.copyfile(source / 'pubspec.lock', runner / 'pubspec.lock')
    container_data = Path.home() / 'Library/Containers' / bundle_id / 'Data'
    entry = (ROOT / 'tool/profiling/combined_refactor_manual.dart.template').read_text()
    entry = render_historical_entrypoint(entry, (source / 'lib/presentation/editor_app.dart').read_text())
    entry = entry.replace('@QA_CONTAINER_DATA_LITERAL@',
                          json.dumps(str(container_data)).replace('$', chr(92) + '$'))
    entry = entry.replace('@QA_GUARD_AUDIT_ATTACH@', 'host.attachAudit(paths.support); await host.preflight("startup-file-ready");' if guard_proof else '')
    entry = entry.replace('@QA_GUARD_FIRST_FRAME@', 'await host.preflight("first-frame-ready");' if guard_proof else '')
    (runner / 'lib/main.dart').write_text(entry)
    shutil.copyfile(ROOT / 'tool/profiling/combined_qa_paths.dart.template',
                    runner / 'lib/combined_qa_paths.dart')
    guard_bytes = guard_source.read_bytes()
    if guard_proof:
        guard_bytes = historical_guard_bytes(guard_bytes, guard_proof['guardSha256'])
    (runner / 'lib/combined_qa_missing_codex.dart').write_bytes(guard_bytes)
    qa_dir = runner / 'qa_inputs'
    qa_dir.mkdir()
    model_names = ['qa-combined-a.mbsketch', 'qa-combined-b.mbsketch',
                   'library-seed.json', 'templates-seed.json']
    input_names = ['legacy-portable-qa.obap', 'valid-shape.svg', 'invalid-svg.svg',
                   'transparency-valid.svg', 'small-blue.jpg',
                   'approved-writing-pencil.wav', 'approved-narration.m4a']
    for name in model_names:
        shutil.copyfile(args.qa_models / name, qa_dir / name)
    for name in input_names:
        shutil.copyfile(args.qa_inputs / name, qa_dir / name)
    for name in model_names + input_names:
        expected = model_proof[name] if name in model_proof else input_proof[name]
        if sha(qa_dir / name) != expected['sha256']:
            raise ValueError(f'Copied input differs from passive proof: {name}')
    expected_guard = guard_proof['guardSha256'] if guard_proof else input_proof['missing_codex_guard.dart']['sha256']
    if sha(runner / 'lib/combined_qa_missing_codex.dart') != expected_guard:
        raise ValueError('Copied guard differs from passive proof')
    (runner / 'assets').symlink_to(source / 'assets', target_is_directory=True)
    # Preserve the actual accepted native host. Only this fresh QA copy's bundle
    # and product identity change; AppDelegate/window/nib/entitlements stay exact.
    shutil.rmtree(runner / 'macos')
    shutil.copytree(source / 'macos', runner / 'macos')
    config = runner / 'macos/Runner/Configs/AppInfo.xcconfig'
    native_config = config.read_text()
    native_config = native_config.replace('PRODUCT_NAME = MBSketch',
                                         'PRODUCT_NAME = CombinedRefactorQA')
    native_config = native_config.replace('PRODUCT_BUNDLE_IDENTIFIER = com.mbsketch.app',
                                         'PRODUCT_BUNDLE_IDENTIFIER = ' + bundle_id)
    config.write_text(native_config)
    host_files = ['Runner/AppDelegate.swift', 'Runner/MainFlutterWindow.swift',
                  'Runner/Release.entitlements', 'Runner/DebugProfile.entitlements',
                  'Runner/Base.lproj/MainMenu.xib', 'Runner.xcodeproj/project.pbxproj']
    for name in host_files:
        if sha(runner / 'macos' / name) != sha(source / 'macos' / name):
            raise ValueError(f'QA native host differs: {name}')
    run([str(args.flutter), 'pub', 'get'], runner, out / 'pub.log')
    run([str(args.flutter), 'analyze', '--no-pub', 'lib'], runner,
        out / 'analyze.log')
    run([str(args.flutter), 'build', 'macos', '--release', '--no-pub'], runner,
        out / 'release.log')
    app = next((runner / 'build/macos/Build/Products/Release').glob('*.app'))
    run(['codesign', '--verify', '--deep', '--strict', str(app)], ROOT,
        out / 'signature.log')
    signed = subprocess.run(['codesign', '--display', '--entitlements', ':-', str(app)],
                            cwd=ROOT, capture_output=True, check=True)
    (out / 'entitlements.log').write_bytes(signed.stdout + signed.stderr)
    actual = plistlib.loads(signed.stdout[signed.stdout.index(b'<?xml'):])
    expected = plistlib.loads((source / 'macos/Runner/Release.entitlements').read_bytes())
    if any(actual.get(key) != value for key, value in expected.items()):
        raise ValueError('Signed entitlements do not match accepted native access')
    bundle = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    if bundle['CFBundleIdentifier'] != bundle_id:
        raise ValueError('Unexpected bundle identity; original settings not isolated')
    manifest = {
        'status': 'Prepared; native startup/input/save/export NOT verified',
        'launched': False, 'referenceCommit': commit, 'documentationHead': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(), 'acceptedIntegrationRef': accepted_ref, 'source': str(source),
        'bundle': str(app), 'sourceArchiveSha256': sha(archive),
        'entrypointSha256': sha(runner / 'lib/main.dart'),
        'qaToolSha256': sha(Path(__file__)),
        'qaTemplateSha256': sha(ROOT / 'tool/profiling/combined_refactor_manual.dart.template'),
        'qaPathsSha256': sha(runner / 'lib/combined_qa_paths.dart'),
        'guardVersion': 'global-logged-v2' if guard_proof else 'inherited-zone-v1',
        'guardProofSha256': sha(args.guard_proof) if args.guard_proof else None,
        'qaMissingCodexSha256': sha(runner / 'lib/combined_qa_missing_codex.dart'),
        'qaInputFiles': {p.name: sha(p) for p in qa_dir.iterdir() if p.is_file()},
        'expectedContainerData': str(container_data),
        'resolvedDependencyLockSha256': sha(runner / 'pubspec.lock'),
        'bundleIdentifier': bundle['CFBundleIdentifier'],
        'qaContainerPath': str(Path.home() / 'Library/Containers' / bundle_id),
        'freshBundleIdentity': True,
        'signedEntitlements': actual,
        'nativeHostFiles': {name: sha(runner / 'macos' / name) for name in host_files},
        'nativeHostLimits': 'Original native startup is preserved, not repaired; actual leased startup/ready/save gate remains. Known optional superclass-call concern requires actual artifact verification, not a generated-host bypass.',
        'sourceFiles': {str(p.relative_to(source)): sha(p)
                        for p in source.rglob('*') if p.is_file()},
        'artifactFiles': {str(p.relative_to(app)): sha(p)
                          for p in app.rglob('*') if p.is_file()},
    }
    (out / 'prepared.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print(json.dumps({'prepared': str(out), 'commit': commit, 'launched': False}))


if __name__ == '__main__':
    main()

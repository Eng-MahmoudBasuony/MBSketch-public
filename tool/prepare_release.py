"""Validate a clean source commit and prepare local GitHub Release attachments."""
import hashlib
import json
import pathlib
import plistlib
import re
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]


def run(*args):
    subprocess.run(args, cwd=ROOT, check=True)


def output(*args):
    return subprocess.check_output(args, cwd=ROOT, text=True).strip()


def flutter_suite_completed(last_line):
    return re.fullmatch(
        r'\d{2,}:\d{2}(?::\d{2})? \+[1-9]\d*(?: ~\d+)?: All tests passed!',
        last_line.strip(),
    ) is not None


def run_flutter_tests():
    # Flutter can exit zero after an interrupted run. Qualify the report from
    # this subprocess, not summaries emitted by earlier native gate commands.
    args = ('flutter', 'test', '--dart-define=NATIVE_EXPORT_TEST=true',
            '--concurrency=1', '--reporter=expanded')
    last_line = ''
    with subprocess.Popen(args, cwd=ROOT, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, text=True) as process:
        for line in process.stdout:
            print(line, end='', flush=True)
            if line.strip():
                last_line = line
        code = process.wait()
    if code:
        raise subprocess.CalledProcessError(code, args)
    if not flutter_suite_completed(last_line):
        raise SystemExit('Flutter tests ended without a complete passing suite; no release is prepared.')


def finalize_bundle(app):
    signature = subprocess.run(
        ['codesign', '-dv', '--verbose=2', str(app)],
        cwd=ROOT, check=True, capture_output=True, text=True,
    ).stderr
    adhoc = 'Signature=adhoc' in signature
    if adhoc:
        # Flutter can update an embedded framework after Xcode seals the app.
        # Finalize only the outer ad-hoc seal; helpers retain their separately
        # signed inherited sandbox entitlements. Never downgrade a named signer.
        run('codesign', '--force', '--sign', '-', '--entitlements',
            str(ROOT / 'macos/Runner/Release.entitlements'), str(app))
    run('codesign', '--verify', '--deep', '--strict', str(app))
    return 'ad-hoc, not notarized' if adhoc else 'existing build signing identity'


def main():
    if output('git', 'status', '--porcelain'):
        raise SystemExit('Commit intended source and fixtures before preparing a release.')
    commit = output('git', 'rev-parse', 'HEAD')
    release = json.loads((ROOT / 'assets/releases/history.json').read_text())[0]
    version, build = release['version'], release['build']
    destination = ROOT / 'artifacts' / 'releases' / version
    if destination.exists():
        raise SystemExit(f'Release output already exists: {destination}; preserve it before retrying.')
    run('python3', 'tool/sync_releases.py', '--check')
    run('git', 'diff', '--check')
    run('python3', 'tool/regression/check.py')
    run('python3', '-m', 'unittest', 'discover', '-s', 'tool/regression', '-p', 'test_*.py')
    run('flutter', 'analyze')
    run('python3', 'tool/verify_native_audio.py')
    run_flutter_tests()
    run('flutter', 'build', 'macos', '--release')
    app = ROOT / 'build/macos/Build/Products/Release/MBSketch.app'
    signing = finalize_bundle(app)
    if output('git', 'status', '--porcelain') or output('git', 'rev-parse', 'HEAD') != commit:
        raise SystemExit('Source changed during validation; commit and validate again.')
    info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
    if (info['CFBundleShortVersionString'], info['CFBundleVersion']) != (version, str(build)):
        raise SystemExit('Built application version does not match release catalog.')
    architecture = output('lipo', '-archs', str(app / 'Contents/MacOS/MBSketch'))
    destination.mkdir(parents=True)
    archive = destination / f'MBSketch-{version}-macos.zip'
    run('ditto', '-c', '-k', '--sequesterRsrc', '--keepParent', str(app), str(archive))
    manifest = destination / 'RELEASE.json'
    manifest.write_text(json.dumps({
        'version': version, 'build': build, 'tag': f'v{version}',
        'commit': commit, 'platform': 'macos', 'architecture': architecture,
        'signing': signing,
        'validation': ['release metadata', 'permanent regression catalog and gate tests', 'flutter analyze',
                       'actual macOS audio source switching and single platform-channel replies',
                       'full sequential Flutter tests with native export enabled',
                       'macOS Release build', 'strict native bundle signature verification'],
    }, indent=2) + '\n')
    checksums = destination / 'SHA256SUMS'
    checksums.write_text(''.join(
        hashlib.sha256(path.read_bytes()).hexdigest() + '  ' + path.name + '\n'
        for path in (archive, manifest)
    ))
    print(f'Prepared {version}+{build} from {commit}: {destination}')


if __name__ == '__main__':
    main()

"""Build/cache pinned helpers and bundle them before the app's final code sign.

Only Apple Silicon is qualified for the first video-annotation runtime. Other
hosts retain the existing drawing app build; its video entry remains unavailable.
No installers, source tags, remote pushes or releases are produced here.
"""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import sys
import tempfile

from build_native_worker import OPENCV_COMMIT, OPENCV_OPTIONS

ROOT = Path(__file__).resolve().parents[2]
HELPERS = ('video-source-inspector', 'video-frame-reader', 'video-tracking-worker')
OPENCV_REMOTE = 'https://github.com/opencv/opencv.git'


def run(*arguments):
    subprocess.run(arguments, check=True)


def digest(path):
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(65536), b''):
            value.update(chunk)
    return value.hexdigest()


def source_key():
    sdk = subprocess.check_output(['xcrun', '--show-sdk-version'], text=True).strip()
    inputs = {str(path.relative_to(ROOT)): digest(path)
              for path in (ROOT / 'tool/video_annotation/native').iterdir() if path.is_file()}
    for name in ('build_native_worker.py', 'bundle_native_tools.py'):
        inputs[name] = digest(ROOT / 'tool/video_annotation' / name)
    inputs.update(opencv=OPENCV_COMMIT, sdk=sdk,
                  options=OPENCV_OPTIONS, architecture=platform.machine())
    return hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()


def verified_package(directory):
    try:
        manifest = json.loads((directory / 'provenance.json').read_text())
        return (manifest['opencvCommit'] == OPENCV_COMMIT and
                all(digest(directory / name) == manifest['artifactHashes'][name]
                    for name in (*HELPERS, 'OpenCV-LICENSE', 'FLANN-LICENSE')))
    except (OSError, KeyError, ValueError):
        return False


def prepare(cache, configured_source):
    cache.mkdir(parents=True, exist_ok=True)
    with (cache / 'build.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        package = cache / source_key()
        if verified_package(package):
            return package
        source = configured_source or cache / f'opencv-{OPENCV_COMMIT}'
        if not source.exists():
            with tempfile.TemporaryDirectory(prefix='opencv-fetch-', dir=cache) as stage:
                checkout = Path(stage) / 'source'
                checkout.mkdir()
                run('git', '-C', str(checkout), 'init')
                run('git', '-C', str(checkout), 'fetch', '--depth', '1', OPENCV_REMOTE, OPENCV_COMMIT)
                run('git', '-C', str(checkout), 'checkout', '--detach', 'FETCH_HEAD')
                checkout.rename(source)
        # Preserve an invalid/incomplete cache for diagnosis instead of deleting
        # it or trusting stale binaries. Publish a freshly built cache atomically.
        with tempfile.TemporaryDirectory(prefix='video-tools-', dir=cache) as stage:
            output = Path(stage) / 'package'
            run(sys.executable, str(ROOT / 'tool/video_annotation/build_native_worker.py'),
                '--source', str(source), '--build', str(cache / 'build'), '--output', str(output),
                '--opencv-build', str(cache / 'opencv-build' / hashlib.sha256(str(source).encode()).hexdigest()),
                '--worker-build', str(cache / 'worker-build' / hashlib.sha256(str(ROOT).encode()).hexdigest()))
            if not verified_package(output):
                raise RuntimeError('Native helper provenance failed.')
            if package.exists():
                package.rename(cache / f'{package.name}-invalid-{os.getpid()}')
            output.rename(package)
        return package


def bundle(app, package, identity):
    contents = app / 'Contents'
    helpers = contents / 'Helpers'
    helpers.mkdir(parents=True, exist_ok=True)
    entitlements = plistlib.dumps({'com.apple.security.app-sandbox': True,
                                  'com.apple.security.inherit': True})
    with tempfile.TemporaryDirectory(prefix='video-helper-sign-') as directory:
        permissions = Path(directory) / 'inherit.plist'
        permissions.write_bytes(entitlements)
        for name in HELPERS:
            destination = helpers / name
            shutil.copy2(package / name, destination)
            run('codesign', '--force', '--sign', identity, '--entitlements', str(permissions), str(destination))
            run('codesign', '--verify', '--strict', str(destination))
    resources = contents / 'Resources'
    resources.mkdir(exist_ok=True)
    shutil.copy2(package / 'OpenCV-LICENSE', resources / 'OpenCV-LICENSE')
    shutil.copy2(package / 'FLANN-LICENSE', resources / 'FLANN-LICENSE')
    manifest = json.loads((package / 'provenance.json').read_text())
    manifest.update(status='bundled Apple Silicon runtime; platform/workflow gates separate',
                    minimumMacOS='12.0', architectures=['arm64'],
                    bundledArtifactHashes={name: digest(helpers / name) for name in HELPERS})
    (resources / 'video-native-provenance.json').write_text(json.dumps(manifest, indent=2) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', type=Path, required=True)
    parser.add_argument('--source', type=Path)
    parser.add_argument('--cache', type=Path)
    parser.add_argument('--identity', default=os.environ.get('EXPANDED_CODE_SIGN_IDENTITY') or '-')
    args = parser.parse_args()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        print('Native video helpers are qualified on Apple Silicon only; drawing build unchanged.')
        return
    cache = args.cache or Path.home() / 'Library/Caches/MBSketch/native-video'
    source = args.source or (Path(os.environ['MBSKETCH_OPENCV_SOURCE'])
                             if os.environ.get('MBSKETCH_OPENCV_SOURCE') else None)
    package = prepare(cache.resolve(), source.resolve() if source else None)
    bundle(args.app.resolve(), package, args.identity)


if __name__ == '__main__':
    main()

"""Sign/run an independent sandbox Flutter texture proof, without user project edits.

Build with --target tool/video_annotation/playback_probe.dart first. The probe
uses the authored browser fixture/ROI; it is not a general tracking benchmark.
Original media is copied read-only into a fresh private app bundle.
"""
import argparse
import json
import hashlib
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]


def private_process_pattern(app):
    return re.escape(str(app / 'Contents/MacOS/MBSketch'))


def run(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    app = output / 'VideoTextureProof.app'
    subprocess.run(['ditto', str(args.bundle), str(app)], check=True)
    info_file = app / 'Contents/Info.plist'
    info = plistlib.loads(info_file.read_bytes())
    identifier = 'com.mbsketch.video-texture-' + output.name
    info.update(CFBundleIdentifier=identifier, CFBundleName='Video Texture Proof', CFBundleDisplayName='Video Texture Proof')
    info_file.write_bytes(plistlib.dumps(info))
    for source, name in [(args.video, 'probe.mov'), (args.metadata, 'probe-metadata.json'), (args.tracking, 'probe-tracking.json')]:
        shutil.copyfile(source, app / 'Contents/Resources' / name)
    if args.audio is not None:
        shutil.copyfile(args.audio, app / 'Contents/Resources/probe-audio.wav')
    if args.native_tools is not None:
        helpers = app / 'Contents/Helpers'
        helpers.mkdir(exist_ok=True)
        for name in ['video-source-inspector', 'video-frame-reader', 'video-tracking-worker']:
            shutil.copy2(args.native_tools / name, helpers / name)
        shutil.copyfile(args.native_tools / 'OpenCV-LICENSE', app / 'Contents/Resources/OpenCV-LICENSE')
    def digest(path):
        result = hashlib.sha256()
        with path.open('rb') as source:
            for block in iter(lambda: source.read(65536), b''):
                result.update(block)
        return result.hexdigest()
    provenance = {str(path.resolve()): digest(path) for path in
        [args.video, args.metadata, args.tracking,
         args.bundle / 'Contents/MacOS/MBSketch',
         args.bundle / 'Contents/Frameworks/App.framework/Versions/A/App']}
    if args.audio is not None:
        provenance[str(args.audio.resolve())] = digest(args.audio)
    if args.native_tools is not None:
        for name in ['video-source-inspector', 'video-frame-reader', 'video-tracking-worker', 'provenance.json']:
            provenance[str((args.native_tools / name).resolve())] = digest(args.native_tools / name)
    (output / 'provenance.json').write_text(json.dumps(provenance, indent=2))
    subprocess.run(['codesign', '--force', '--deep', '--sign', '-', '--entitlements', str(ROOT / 'macos/Runner/Release.entitlements'), str(app)], check=True)
    if args.native_tools is not None or (app / 'Contents/Helpers').exists():
        inherit = output / 'helper-entitlements.plist'
        inherit.write_bytes(plistlib.dumps({'com.apple.security.app-sandbox': True, 'com.apple.security.inherit': True}))
        for helper in (app / 'Contents/Helpers').iterdir():
            subprocess.run(['codesign', '--force', '--sign', '-', '--entitlements', str(inherit), str(helper)], check=True)
        subprocess.run(['codesign', '--force', '--sign', '-', '--entitlements', str(ROOT / 'macos/Runner/Release.entitlements'), str(app)], check=True)
    subprocess.run(['codesign', '--verify', '--deep', '--strict', str(app)], check=True)
    subprocess.run(['open', '-n', str(app)], check=True)
    evidence = Path.home() / 'Library/Containers' / identifier / 'Data/tmp/video-native-probe'
    deadline = time.monotonic() + args.timeout
    memory_samples = []
    launched_at = time.monotonic()
    next_memory_sample = launched_at
    try:
        while not (evidence / 'validation.json').exists():
            if time.monotonic() > deadline:
                raise TimeoutError(f'Native Flutter probe produced no result within {args.timeout} seconds.')
            if args.sample_memory and time.monotonic() >= next_memory_sample:
                processes = subprocess.run(
                    ['pgrep', '-f', private_process_pattern(app)],
                    capture_output=True, text=True)
                for pid in processes.stdout.split():
                    rss = subprocess.run(['ps', '-p', pid, '-o', 'rss='],
                                         capture_output=True, text=True)
                    if rss.stdout.strip().isdigit():
                        memory_samples.append({'elapsedSeconds': time.monotonic() - launched_at,
                                               'epochMs': round(time.time() * 1000),
                                               'pid': int(pid), 'rssKiB': int(rss.stdout.strip())})
                next_memory_sample = time.monotonic() + 1
            time.sleep(.2)
        for source in evidence.iterdir():
            if source.name == 'validation.json' or source.suffix in ['.png', '.mp4', '.wav']:
                shutil.copyfile(source, output / source.name)
        result = json.loads((output / 'validation.json').read_text())
        print(json.dumps(result, ensure_ascii=False))
        if not result.get('success'):
            raise RuntimeError('Native Flutter probe failed; retained evidence.')
    finally:
        if args.sample_memory:
            (output / 'rss-samples.json').write_text(json.dumps({
                'qualification': 'Native process RSS only; not Dart retained heap or GPU allocation attribution',
                'samples': memory_samples}, indent=2) + '\n')
        # Only our fresh private executable, never a user's open MBSketch instance.
        # macOS may retain launch arguments after the executable path. Match
        # the escaped, fresh private path without an end-of-command assumption.
        # A broad product-name match could terminate the user's editor.
        processes = subprocess.run(
            ['pgrep', '-f', private_process_pattern(app)],
            capture_output=True, text=True)
        for value in processes.stdout.split():
            subprocess.run(['kill', value], check=False)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundle', type=Path, required=True)
    parser.add_argument('--video', type=Path, required=True)
    parser.add_argument('--metadata', type=Path, required=True)
    parser.add_argument('--tracking', type=Path, required=True)
    parser.add_argument('--audio', type=Path)
    parser.add_argument('--native-tools', type=Path)
    parser.add_argument('--timeout', type=float, default=30)
    parser.add_argument('--sample-memory', action='store_true')
    parser.add_argument('--output', type=Path, required=True)
    run(parser.parse_args())

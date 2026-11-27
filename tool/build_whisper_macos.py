"""Build the pinned Apple Silicon speech helpers from a local whisper.cpp checkout."""
import argparse
import hashlib
import json
import pathlib
import platform
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
COMMIT = '48f628a84833905ee4a0658ee6d4a5c915ce1997'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=pathlib.Path, required=True)
    parser.add_argument('--build', type=pathlib.Path, required=True)
    args = parser.parse_args()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        parser.error('Build on macOS Apple Silicon.')
    source, build = args.source.resolve(), args.build.resolve()
    actual = subprocess.check_output(['git', '-C', str(source), 'rev-parse', 'HEAD'], text=True).strip()
    if actual != COMMIT:
        parser.error('The source must be the pinned whisper.cpp v1.8.7 commit.')
    subprocess.run(['cmake', '-S', str(source), '-B', str(build),
                    '-DCMAKE_BUILD_TYPE=Release', '-DBUILD_SHARED_LIBS=OFF',
                    '-DGGML_METAL_EMBED_LIBRARY=ON', '-DWHISPER_BUILD_TESTS=OFF'], check=True)
    subprocess.run(['cmake', '--build', str(build), '--target', 'whisper-cli', '-j4'], check=True)
    destination = ROOT / 'assets/native_tools/whisper'
    normal, sandbox = destination / 'whisper-macos', destination / 'whisper-macos-sandbox'
    shutil.copy2(build / 'bin/whisper-cli', normal)
    shutil.copy2(normal, sandbox)
    subprocess.run(['codesign', '--force', '--sign', '-', '--entitlements',
                    str(destination / 'Sandbox.entitlements'), str(sandbox)], check=True)
    shutil.copyfile(source / 'LICENSE', destination / 'LICENSE')
    metadata = destination / 'provenance.json'
    record = json.loads(metadata.read_text())
    record['executables'] = {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                             for p in [normal, sandbox]}
    metadata.write_text(json.dumps(record, indent=2) + '\n')
    print('Updated helpers and provenance. Update the runtime digest and revalidate the native sandbox test.')


if __name__ == '__main__':
    main()

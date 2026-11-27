"""Exercise actual macOS players and reject duplicate platform-channel replies."""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]


def main():
    if sys.platform != 'darwin':
        raise SystemExit('Native audio validation requires macOS.')
    subprocess.run([sys.executable, 'tool/verify_darwin_channel_contract.py'], cwd=ROOT, check=True)
    result = subprocess.run(
        ['flutter', 'test', 'integration_test/scene_audio_native_test.dart', '-d', 'macos'],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
    )
    print(result.stdout, end='')
    if result.returncode:
        raise SystemExit(result.returncode)
    if 'Message responses can be sent only once' in result.stdout:
        raise SystemExit('Native audio sent a duplicate Flutter platform-channel reply.')
    print('Native audio source switching and single-response validation passed.')


if __name__ == '__main__':
    main()

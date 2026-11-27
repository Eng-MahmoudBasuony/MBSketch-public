"""Run the isolated macOS audit and retire only its newly launched processes."""
import argparse
import os
import pathlib
import signal
import shutil
import tempfile
import subprocess
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
RUNNER = ROOT / 'artifacts/profiling/runner'
EXECUTABLE = RUNNER / 'build/macos/Build/Products/Profile/mbsketch_profile.app/Contents/MacOS/mbsketch_profile'


def owned_processes():
    output = subprocess.check_output(['ps', '-axo', 'pid=,comm='], text=True)
    result = set()
    for line in output.splitlines():
        fields = line.strip().split(maxsplit=1)
        if len(fields) == 2 and fields[1] == str(EXECUTABLE):
            result.add(int(fields[0]))
    return result


def retire(before):
    owned = owned_processes() - before
    for pid in owned:
        try:
            os.kill(pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
    # Some native audit sessions handle TERM without exiting the process.
    deadline = time.monotonic() + 2
    while owned & owned_processes() and time.monotonic() < deadline:
        time.sleep(.1)
    for pid in owned & owned_processes():
        try:
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    if owned:
        print('Retired isolated audit processes:', ', '.join(map(str, sorted(owned))))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ['timeline', 'focus', 'cpu', 'review']:
        parser.add_argument('--' + option, action='store_true')
    parser.add_argument('--project', type=pathlib.Path, help='Read-only local project fixture for timeline audit')
    args = parser.parse_args()
    before = owned_processes()
    staging = None
    original_spec = None
    relative_input = None
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], cwd=ROOT, check=True)
        command = ['flutter', 'drive', '--profile', '-d', 'macos',
                   '--driver=test_driver/driver.dart', '--target=integration_test/editor_performance_test.dart']
        for option in ['timeline', 'focus', 'cpu']:
            if getattr(args, option):
                command.append('--dart-define=MBSKETCH_' + option.upper() + '_PROFILE=true')
        if args.project:
            # Bundle an isolated copy; the sandbox never reads user folders.
            staging = tempfile.TemporaryDirectory(prefix='audit-fixture-', dir=RUNNER)
            project_copy = pathlib.Path(staging.name) / 'project.mbsketch'
            shutil.copyfile(args.project, project_copy)
            relative_input = pathlib.Path(staging.name).relative_to(RUNNER)
            asset = (relative_input / project_copy.name).as_posix()
            spec = RUNNER / 'pubspec.yaml'
            original_spec = spec.read_text()
            if '  assets:\n' not in original_spec:
                raise RuntimeError('Runner asset catalog is missing')
            spec.write_text(original_spec.replace('  assets:\n', '  assets:\n    - ' + asset + '\n', 1))
            command.extend(['--dart-define=MBSKETCH_AUDIT_ASSET=' + asset,
                            '--dart-define=MBSKETCH_AUDIT_BYTES=' + str(project_copy.stat().st_size)])
        if args.review:
            command.append('--dart-define=MBSKETCH_TIMELINE_REVIEW=true')
        subprocess.run(command, cwd=RUNNER, check=True)
    finally:
        retire(before)
        if original_spec is not None:
            (RUNNER / 'pubspec.yaml').write_text(original_spec)
        if relative_input is not None:
            for bundle in [RUNNER / 'build/flutter_assets',
                           RUNNER / 'build/macos/Build/Products/Profile/App.framework/Resources/flutter_assets',
                           RUNNER / 'build/macos/Build/Products/Profile/mbsketch_profile.app/Contents/Frameworks/App.framework/Resources/flutter_assets']:
                shutil.rmtree(bundle / relative_input, ignore_errors=True)
        if staging is not None:
            staging.cleanup()


if __name__ == '__main__':
    main()

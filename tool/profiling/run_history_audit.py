"""Measure history in the isolated native macOS Profile runner, without user projects."""
import argparse
import importlib.util
import json
import pathlib
import shutil
import subprocess

HERE = pathlib.Path(__file__).resolve()
ROOT = HERE.parents[2]
if not (ROOT / 'pubspec.yaml').exists():
    raise SystemExit('Run from the MBSketch repository')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=pathlib.Path, required=True)
    parser.add_argument('--lifecycle', action='store_true', help='Audit gesture invalidation during project loads only')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        raise SystemExit('Output already exists; preserve the earlier measurement')
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audit)
    before = audit.owned_processes()
    runner = audit.RUNNER
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], cwd=ROOT, check=True)
        template = HERE.with_name('gesture_lifecycle.dart.template' if args.lifecycle else 'undo_history.dart.template')
        shutil.copyfile(template, runner / 'integration_test/undo_history_test.dart')
        output.parent.mkdir(parents=True, exist_ok=True)
        driver = runner / 'test_driver/history_driver.dart'
        # URI percent encoding avoids Dart interpolation in output paths.
        driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\n"
                          "Future<void> main() => integrationDriver(responseDataCallback: (data) async {\n"
                          f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(const JsonEncoder.withIndent('  ').convert(data));\n"
                          "});\n")
        subprocess.run(['flutter', 'drive', '--profile', '-d', 'macos',
                        '--driver=test_driver/history_driver.dart',
                        '--target=integration_test/undo_history_test.dart'], cwd=runner, check=True)
    finally:
        audit.retire(before)


if __name__ == '__main__':
    main()

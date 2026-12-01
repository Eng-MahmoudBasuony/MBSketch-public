"""Measure preview startup in the isolated native macOS Profile runner, without user projects."""
import argparse
import importlib.util
import json
import pathlib
import shutil
import subprocess
import preview_cleanup_observer

HERE = pathlib.Path(__file__).resolve()
from qa_source_layout import write_qa_template, resolve_source_file

ROOT = HERE.parents[2]
if not (ROOT / 'pubspec.yaml').exists():
    raise SystemExit('Run from the MBSketch repository')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=pathlib.Path, required=True)
    parser.add_argument('--memory-probe', action='store_true', help='Hold the disposed runner briefly for external vmmap summary')
    parser.add_argument('--checkout', type=pathlib.Path, required=True,
                        help='Separate QA source checkout; current production is never instrumented')
    parser.add_argument('--batches', type=int, default=6, choices=range(1, 31))
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        raise SystemExit('Output already exists; preserve the earlier measurement')
    preview_cleanup_observer.install(args.checkout)
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audit)
    before = audit.owned_processes()
    runner = audit.RUNNER
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], cwd=ROOT, check=True)
        spec_path = runner / 'pubspec.yaml'
        spec_text = spec_path.read_text()
        spec_text = spec_text.replace(f'    path: {ROOT}\n', f'    path: {args.checkout.resolve()}\n', 1)
        spec_path.write_text(spec_text)
        subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
        template = HERE.with_name('preview_start.dart.template')
        write_qa_template(template, runner / 'integration_test/preview_start_test.dart', args.checkout.resolve())
        output.parent.mkdir(parents=True, exist_ok=True)
        driver = runner / 'test_driver/preview_start_driver.dart'
        # URI percent encoding avoids Dart interpolation in output paths.
        driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\n"
                          "Future<void> main() => integrationDriver(responseDataCallback: (data) async {\n"
                          f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(const JsonEncoder.withIndent('  ').convert(data));\n"
                          "});\n")
        subprocess.run(['flutter', 'drive', '--profile', '-d', 'macos',
                        '--driver=test_driver/preview_start_driver.dart',
                        '--target=integration_test/preview_start_test.dart',
                        f'--dart-define=MBSKETCH_PREVIEW_BATCHES={args.batches}',
                        *(['--dart-define=MBSKETCH_PREVIEW_MEMORY_PROBE=true'] if args.memory_probe else [])], cwd=runner, check=True, timeout=300)
    finally:
        audit.retire(before)


if __name__ == '__main__':
    main()

"""Observe PNG phases in a separate QA snapshot and isolated macOS Profile runner."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess

import png_zip_observer

from qa_source_layout import write_qa_template, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--install-observer', action='store_true')
    parser.add_argument('--failures-only', action='store_true')
    parser.add_argument('--focus-long', action='store_true')
    parser.add_argument('--completion-only', action='store_true')
    args = parser.parse_args()
    if sum([args.focus_long, args.failures_only, args.completion_only]) > 1:
        parser.error('Choose one focused mode')
    checkout = args.checkout.resolve()
    output = args.output.resolve()
    if checkout == ROOT or ROOT in checkout.parents or output.exists():
        raise SystemExit('Separate checkout and fresh output required')
    if args.install_observer:
        png_zip_observer.install(checkout)
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audit)
    before = audit.owned_processes()
    original = None
    runner = audit.RUNNER
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], check=True)
        path = runner / 'pubspec.yaml'
        original = path.read_text()
        anchor = f'    path: {ROOT}\n'
        if original.count(anchor) != 1:
            raise ValueError('Unexpected runner dependency; refusing ambiguous replacement')
        path.write_text(original.replace(anchor, f'    path: {checkout}\n', 1))
        subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
        write_qa_template(ROOT / 'tool/profiling/png_zip.dart.template', runner / 'integration_test/png_zip_test.dart', checkout)
        driver = runner / 'test_driver/png_zip_driver.dart'
        output.parent.mkdir(parents=True, exist_ok=True)
        driver.write_text(
            "import 'dart:convert';\nimport 'dart:io';\n"
            "import 'package:integration_test/integration_test_driver.dart';\n"
            "Future<void> main() => integrationDriver(responseDataCallback: (data) async {\n"
            f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(const JsonEncoder.withIndent('  ').convert(data));\n"
            "});\n")
        subprocess.run([
            'flutter', 'drive', '--profile', '-d', 'macos',
            '--driver=test_driver/png_zip_driver.dart',
            '--target=integration_test/png_zip_test.dart',
            *(['--dart-define=PNG_AUDIT_FAILURES_ONLY=true'] if args.failures_only else []),
            *(['--dart-define=PNG_AUDIT_FOCUS_LONG=true'] if args.focus_long else []),
            *(['--dart-define=PNG_AUDIT_COMPLETION_ONLY=true'] if args.completion_only else []),
        ], cwd=runner, check=True, timeout=1800)
    finally:
        audit.retire(before)
        if original is not None:
            (runner / 'pubspec.yaml').write_text(original)
            subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)


if __name__ == '__main__':
    main()

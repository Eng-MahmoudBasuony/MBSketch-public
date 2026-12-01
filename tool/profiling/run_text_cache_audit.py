"""Compare text cache identity in the isolated native Profile runner."""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import text_cache_observer

from qa_source_layout import write_qa_template, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--install-observer', action='store_true')
    parser.add_argument('--memory-probe', action='store_true', help='Hold cache-only phase for external native-region inspection')
    parser.add_argument('--steady-check', action='store_true', help='Additional settled preview/scrubbing frame check')
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists(): raise SystemExit('Preserve the previous report; use a fresh path')
    checkout = args.checkout.resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise SystemExit('Separate QA checkout required')
    if args.install_observer: text_cache_observer.install(checkout)
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec); spec.loader.exec_module(audit)
    before = audit.owned_processes()
    runner = audit.RUNNER
    original = None
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], cwd=ROOT, check=True)
        path = runner / 'pubspec.yaml'; original = path.read_text()
        path.write_text(original.replace(f'    path: {ROOT}\n', f'    path: {checkout}\n', 1))
        subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
        write_qa_template(ROOT / 'tool/profiling/text_cache.dart.template', runner / 'integration_test/text_cache_test.dart', checkout)
        output.parent.mkdir(parents=True, exist_ok=True)
        driver = runner / 'test_driver/text_cache_driver.dart'
        driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\n"
                          "Future<void> main() => integrationDriver(responseDataCallback: (data) async {\n"
                          f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(const JsonEncoder.withIndent('  ').convert(data));\n"
                          "});\n")
        subprocess.run(['flutter', 'drive', '--profile', '-d', 'macos',
                        '--driver=test_driver/text_cache_driver.dart',
                        '--target=integration_test/text_cache_test.dart',
                        *(['--dart-define=TEXT_CACHE_STEADY_CHECK=true'] if args.steady_check else []),
                        *(['--dart-define=MBSKETCH_ARTWORK_MEMORY_PROBE=true'] if args.memory_probe else [])], cwd=runner, check=True, timeout=300)
    finally:
        audit.retire(before)
        if original is not None:
            (runner / 'pubspec.yaml').write_text(original)
            subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)

if __name__ == '__main__': main()

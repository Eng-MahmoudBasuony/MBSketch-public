"""Compare final PNG ZIP assembly in disposable snapshots; never patch production."""
import argparse
import ctypes
import importlib.util
import json
from pathlib import Path
import re
import shutil
import subprocess
import threading
import time

import png_zip_observer

from qa_source_layout import write_qa_template, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]


def install(checkout, candidate):
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Separate QA checkout required')
    file = resolve_source_file(checkout, 'lib/core/media/export_service.dart', 'lib/infrastructure/export_service.dart')
    if candidate:
        s = file.read_text()
        anchor = 'return await encodePngArchive(archive);'
        if s.count(anchor) != 1:
            raise ValueError('Unexpected candidate')
        # Use exactly the previous observer's frame clocks, then swap only assembly.
        file.write_text(s.replace(anchor, 'return Uint8List.fromList(ZipEncoder().encode(archive));'))
    png_zip_observer.install(checkout)
    s = file.read_text()
    if candidate:
        a = s.index('    final encoded = ZipEncoder().encode(archive);')
        b = s.index('    return result;', a) + len('    return result;')
        s = s[:a] + '''    final result = await encodePngArchive(archive);
    pngAuditTimes['assemblyUs'] = clock.elapsedMicroseconds;
    return result;''' + s[b:]
    else:
        # No GC/async checkpoint inside assembly; do not distort transient overlap.
        s = s.replace("    await observe('afterZip', {'pngBytes': totalBytes, 'zipBytes': encoded.length});", '')
        s = s.replace("    await observe('afterCopy', {'zipBytes': result.length, 'encodedBytes': encoded.length, 'pngBytes': totalBytes});", '')
    file.write_text(s)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--candidate', action='store_true')
    parser.add_argument('--install-observer', action='store_true')
    parser.add_argument('--extended', action='store_true')
    args = parser.parse_args()
    checkout, output = args.checkout.resolve(), args.output.resolve()
    if checkout == ROOT or ROOT in checkout.parents or output.exists():
        raise ValueError('Separate checkout/fresh output required')
    if args.install_observer:
        install(checkout, args.candidate)
    spec = importlib.util.spec_from_file_location('audit', ROOT / 'tool/profiling/run_audit.py')
    audit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audit)
    before = audit.owned_processes()
    original = None
    samples, active, stop = [], {}, threading.Event()
    # Darwin proc_taskinfo: resident_size is the second uint64; struct size96.
    libproc = ctypes.CDLL('/usr/lib/libproc.dylib')
    libproc.proc_pidinfo.argtypes = [ctypes.c_int, ctypes.c_int, ctypes.c_uint64,
                                   ctypes.c_void_p, ctypes.c_int]
    def sample():
        while not stop.wait(.01):
            current = dict(active)
            pid = current.get('pid')
            if pid:
                buf = ctypes.create_string_buffer(96)
                if libproc.proc_pidinfo(pid, 4, 0, buf, 96) == 96:
                    resident = ctypes.c_uint64.from_buffer(buf, 8).value
                    samples.append({'run': current['run'], 'rss': resident,
                                    'time': time.time()})
    thread = threading.Thread(target=sample, daemon=True)
    try:
        subprocess.run(['python3', str(ROOT / 'tool/profiling/prepare_runner.py')], check=True)
        runner = audit.RUNNER
        path = runner / 'pubspec.yaml'
        original = path.read_text()
        anchor = f'    path: {ROOT}\n'
        if original.count(anchor) != 1:
            raise ValueError('Unexpected runner dependency')
        path.write_text(original.replace(anchor, f'    path: {checkout}\n', 1))
        subprocess.run(['flutter', 'pub', 'get'], cwd=runner, check=True)
        write_qa_template(ROOT / 'tool/profiling/png_file.dart.template', runner / 'integration_test/png_file_test.dart', checkout)
        driver = runner / 'test_driver/png_file_driver.dart'
        output.parent.mkdir(parents=True, exist_ok=True)
        driver.write_text("import 'dart:convert';\nimport 'dart:io';\nimport 'package:integration_test/integration_test_driver.dart';\n"
                         "Future<void> main() => integrationDriver(responseDataCallback: (data) async {\n"
                         f"await File.fromUri(Uri.parse({json.dumps(output.as_uri())})).writeAsString(jsonEncode(data));\n"
                         "});\n")
        thread.start()
        command = ['flutter', 'drive', '--profile', '-d', 'macos',
                   '--driver=test_driver/png_file_driver.dart',
                   '--target=integration_test/png_file_test.dart']
        if args.extended:
            command.append('--dart-define=PNG_FILE_EXTENDED=true')
        with subprocess.Popen(command, cwd=runner, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True, bufsize=1) as process:
            for line in process.stdout:
                print(line, end='', flush=True)
                match = re.search(r'PNG_FILE_START (\d+) (\d+)', line)
                if match:
                    active.update(pid=int(match[1]), run=int(match[2]))
                if 'PNG_FILE_SAVE_DONE' in line:
                    active.clear()
            if process.wait() != 0:
                raise RuntimeError('Profile run failed; see log')
        data = json.loads(output.read_text())
        for i, run in enumerate(data['runs']):
            values = [s['rss'] for s in samples if s['run'] == i]
            run['externalSampledPeakRss'] = max(values, default=None)
            run['externalSampleCount'] = len(values)
        data['candidate'] = args.candidate
        data['sampling'] = 'External proc_pidinfo nominal10ms; excludes validation; sampled lower bound, not exact transient peak'
        output.write_text(json.dumps(data, indent=2))
        output.with_suffix('.rss.json').write_text(json.dumps(samples))
    finally:
        stop.set()
        if thread.is_alive():
            thread.join(timeout=1)
        audit.retire(before)
        if original is not None:
            (audit.RUNNER / 'pubspec.yaml').write_text(original)
            subprocess.run(['flutter', 'pub', 'get'], cwd=audit.RUNNER, check=True)


if __name__ == '__main__':
    main()

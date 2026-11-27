"""Measure one owned macOS whisper inference process, without printing its transcript."""
import argparse
import json
import pathlib
import re
import subprocess
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ['executable', 'model', 'audio', 'output']:
        parser.add_argument('--' + name, type=pathlib.Path, required=True)
    args = parser.parse_args()
    started = time.monotonic()
    result = subprocess.run(['/usr/bin/time', '-l', str(args.executable.resolve()),
                             '-m', str(args.model.resolve()), '-f', str(args.audio.resolve()),
                             '-l', 'auto', '-ml', '1', '-sow', '-np', '-t', '4'],
                            capture_output=True, text=True, timeout=180)
    record = {'elapsedMs': round((time.monotonic() - started) * 1000),
              'exitCode': result.returncode,
              'scope': 'Owned whisper child, cold model load; PCM already decoded. macOS time metrics.'}
    for label in ['maximum resident set size', 'peak memory footprint']:
        match = re.search(r'^\s*(\d+)\s+' + re.escape(label) + r'\s*$', result.stderr, re.MULTILINE)
        record[label] = int(match.group(1)) if match else None
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(record, indent=2) + '\n')
    print(json.dumps(record))
    if result.returncode:
        raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()

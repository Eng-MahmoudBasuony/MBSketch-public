#!/usr/bin/env python3
"""Run actual Flutter/Chrome text tests with the application's offline bridge."""
import functools
import argparse
import http.server
import json
from pathlib import Path
import subprocess
import threading

ROOT = Path(__file__).resolve().parents[1]
TESTS = [
    'test/text_color_runs_test.dart', 'test/code_text_test.dart',
    'test/light_text_reveal_test.dart',
]
FONT_PATHS = {
    f'/assets/fonts/{path.name}'
    for path in (ROOT / 'assets/fonts').glob('*.ttf')
    if path.is_file() and path.resolve().is_relative_to(ROOT / 'assets/fonts')
}

class BridgeHandler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path != '/web/mb_harfbuzz_bridge.js' and not self.path.startswith('/web/vendor/harfbuzzjs/') and self.path not in FONT_PATHS:
            self.send_error(404)
            return
        super().do_GET()

    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Cross-Origin-Resource-Policy', 'cross-origin')
        super().end_headers()

    def log_message(self, *_args):
        pass

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--test', action='append', choices=TESTS)
    parser.add_argument('--plain-name')
    args = parser.parse_args()
    handler = functools.partial(BridgeHandler, directory=str(ROOT))
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), handler)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        url = f'http://127.0.0.1:{server.server_port}/web/mb_harfbuzz_bridge.js'
        fixtures = {
            name: json.loads((ROOT / f'test/fixtures/technical_boards/{name}.json').read_text())
            for name in ['code', 'code_ar']
        }
        # Flutter's browser runner ignores --concurrency. Separate processes
        # keep only one compiled suite/browser workload resident at a time.
        for test in args.test or TESTS:
            result = subprocess.run([
                'flutter', 'test', '--no-pub', '--platform=chrome', '--reporter=expanded',
                f'--dart-define=TEXT_SHAPING_BRIDGE_URL={url}',
                f'--dart-define=TECHNICAL_REVEAL_FIXTURES={json.dumps(fixtures)}',
                *(['--plain-name', args.plain_name] if args.plain_name else []),
                test,
            ], cwd=ROOT, check=False)
            if result.returncode:
                return result.returncode
        return 0
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=2)

if __name__ == '__main__':
    raise SystemExit(main())

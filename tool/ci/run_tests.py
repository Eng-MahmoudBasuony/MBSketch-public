"""Execute an explicit test plan without treating an empty selection as all."""

import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]


def command(plan, root):
    if plan.get('schemaVersion') != 1 or plan.get('mode') not in {'none', 'affected', 'full'}:
        raise ValueError('Unsupported test plan')
    tests = plan.get('tests')
    if not isinstance(tests, list) or any(not isinstance(p, str) for p in tests) or len(set(tests)) != len(tests):
        raise ValueError('Invalid test selection')
    for name in tests:
        path = Path(name)
        if (path.is_absolute() or '..' in path.parts or not name.startswith('test/')
                or not name.endswith('_test.dart') or not (root / path).is_file()
                or not (root / path).resolve().is_relative_to(root.resolve())):
            raise ValueError(f'Unsafe or missing selected test: {name}')
    mode = plan['mode']
    if mode == 'none':
        if tests:
            raise ValueError('No-tests plan contains tests')
        return None
    if (mode == 'affected' and not tests) or (mode == 'full' and tests):
        raise ValueError('Ambiguous empty/full test selection')
    return ['flutter', 'test', '--no-pub', '--concurrency=1',
            '--dart-define=NATIVE_EXPORT_TEST=true', '--reporter=expanded',
            '--file-reporter=json:artifacts/hosted-quality/tests.jsonl', *tests]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--plan', type=Path, required=True)
    args = parser.parse_args()
    plan = json.loads(args.plan.read_text())
    head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    if plan['head'] != head:
        raise ValueError('Test plan source does not match checkout')
    selected = command(plan, ROOT)
    if selected is None:
        print('No affected Flutter tests; no Flutter test process started.')
        return 0
    return subprocess.run(selected, cwd=ROOT).returncode


if __name__ == '__main__':
    raise SystemExit(main())

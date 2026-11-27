"""Generate version and CHANGELOG from assets/releases/history.json; --check is read-only."""
import json
import re
import sys
from pathlib import Path
root = Path(__file__).resolve().parents[1]
entries = json.loads((root / 'assets/releases/history.json').read_text())
versions = [tuple(map(int, item['version'].split('.'))) for item in entries]
assert versions == sorted(set(versions), reverse=True), 'Versions must be unique and newest first'
assert all(item['en'] and item['ar'] for item in entries), 'Both languages are required'
current = entries[0]
assert isinstance(current['build'], int) and current['build'] > 0
pubspec = root / 'pubspec.yaml'
outputs = {
    pubspec: re.sub(r'^version: .+$', f"version: {current['version']}+{current['build']}", pubspec.read_text(), flags=re.M),
    root / 'CHANGELOG.md': '\n\n'.join('# ' + item['version'] + '\n\n' + '\n'.join('- ' + line for line in item['en']) for item in entries) + '\n\nFull reference fidelity and performance equivalence remain under development; see docs/PORT_STATUS.md.\n',
}
for path, expected in outputs.items():
    if '--check' in sys.argv:
        assert path.read_text() == expected, f'{path.name} is stale: run python3 tool/sync_releases.py'
    else:
        path.write_text(expected)

"""Validate permanent regression contracts and run their existing Flutter checks."""
import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / 'tool/regression/contracts.json'


def load_contracts(root=ROOT, catalog=CATALOG):
    data = json.loads(catalog.read_text())
    if data.get('schemaVersion') != 1 or not data.get('contracts'):
        raise ValueError('Expected non-empty version 1 regression catalog.')
    seen = set()
    for contract in data['contracts']:
        identity = contract.get('id')
        if not isinstance(identity, str) or not identity or identity in seen:
            raise ValueError(f'Invalid or duplicate contract ID: {identity}')
        seen.add(identity)
        if not contract.get('behavior') or not contract.get('tests') or not contract.get('manualChecks'):
            raise ValueError(f'{identity}: behavior, tests and manual checks are required.')
        for field in ('tests', 'fixtures', 'nativeTests'):
            values = contract.get(field)
            if not isinstance(values, list) or len(values) != len(set(values)):
                raise ValueError(f'{identity}: invalid {field} list.')
            for value in values:
                path = Path(value)
                if path.is_absolute() or '..' in path.parts or not value:
                    raise ValueError(f'{identity}: unsafe path {value}')
                resolved = (root / path).resolve()
                if not resolved.is_relative_to(root.resolve()) or not resolved.is_file():
                    raise ValueError(f'{identity}: missing or external {field}: {value}')
                if field != 'fixtures':
                    expected = 'test' if field == 'tests' else 'integration_test'
                    if path.parts[0] != expected or not value.endswith('_test.dart'):
                        raise ValueError(f'{identity}: invalid test path: {value}')
    return data['contracts']


def select_contracts(contracts, ids):
    known = {item['id'] for item in contracts}
    unknown = set(ids) - known
    if unknown:
        raise ValueError(f'Unknown contracts: {sorted(unknown)}')
    return [item for item in contracts if not ids or item['id'] in ids]


def flutter_command(contracts):
    paths = list(dict.fromkeys(path for item in contracts for path in item['tests']))
    return ['flutter', 'test', '--no-pub', '--dart-define=NATIVE_EXPORT_TEST=true',
            '--concurrency=1', *paths]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--run', action='store_true', help='Run focused automated contracts after structural validation.')
    parser.add_argument('--contract', action='append', default=[], help='Select a contract ID (repeatable); default all.')
    args = parser.parse_args()
    try:
        contracts = select_contracts(load_contracts(), args.contract)
    except (ValueError, TypeError, KeyError, OSError) as error:
        parser.exit(1, f'Regression catalog rejected: {error}\n')
    print(f'Validated {len(contracts)} permanent regression contracts.', flush=True)
    if args.run:
        subprocess.run(flutter_command(contracts), cwd=ROOT, check=True)
    for item in contracts:
        for path in item['nativeTests']:
            print(f"Separate native gate [{item['id']}]: {path}")
        for check in item['manualChecks']:
            print(f"Manual gate [{item['id']}]: {check}")
    print('Catalog validation alone is not execution; focused tests do not replace the full suite, native or manual gates.')


if __name__ == '__main__':
    main()

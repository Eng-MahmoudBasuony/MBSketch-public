#!/usr/bin/env python3
"""Compare fresh actual timing/template headless groups, not native/performance."""
import argparse
import hashlib
import json
from pathlib import Path


def compare(reference, candidate):
    a = json.loads((reference / 'manifest.json').read_text())
    b = json.loads((candidate / 'manifest.json').read_text())
    for field in ['protocol', 'viewportHeight', 'dpr', 'fonts', 'crossings']:
        if a[field] != b[field]:
            raise ValueError(f'Changed {field}')
    aa = {entry['name']: entry for entry in a['captures']}
    bb = {entry['name']: entry for entry in b['captures']}
    if len(aa) != 64 or len(bb) != 64 or set(aa) != set(bb):
        raise ValueError('Expected matching 64 unique captures')
    if len(a['crossings']) != 4:
        raise ValueError('Expected four responsive traces')
    for name in aa:
        if aa[name] != bb[name]:
            raise ValueError(f'Changed pixels/geometry/observation: {name}')
        for root, entry in [(reference, aa[name]), (candidate, bb[name])]:
            png = (root / f'{name}.png').read_bytes()
            if hashlib.sha256(png).hexdigest() != entry['pngSha256']:
                raise ValueError(f'PNG evidence differs from manifest: {root}/{name}')
    return {'matchedCaptures': len(aa), 'matchedCrossings': len(a['crossings']),
            'headlessOnly': True, 'performanceOrNativeClaim': False}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('reference', type=Path)
    parser.add_argument('candidate', type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Fresh comparison output required')
    result = compare(args.reference, args.candidate)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))


if __name__ == '__main__':
    main()

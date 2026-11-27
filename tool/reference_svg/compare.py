"""Compare captured bounds only; never synthesize missing WPF measurements."""
import argparse
import json
import math
from pathlib import Path


def compare(reference, actual):
    if reference['schema'] != 1 or actual['schema'] != 1:
        raise ValueError('Unsupported schema')
    if reference['inputSha256'] != actual['inputSha256']:
        raise ValueError('Input hashes differ; captures are not comparable')
    def indexed(capture):
        rows = {row['id']: row for row in capture['cases']}
        if len(rows) != len(capture['cases']):
            raise ValueError('Duplicate case IDs')
        return rows
    expected, observed = indexed(reference), indexed(actual)
    if not expected or expected.keys() != observed.keys():
        raise ValueError('Missing or unexpected cases')
    rows = []
    for name, case in expected.items():
        ref, got = case['paintBounds'], observed[name]['paintBounds']
        if (not isinstance(ref, list) or not isinstance(got, list)
                or len(ref) != 4 or len(got) != 4
                or not all(math.isfinite(v) for v in ref + got)):
            raise ValueError(f'Invalid bounds: {name}')
        delta = [b - a for a, b in zip(ref, got)]
        rows.append({'id': name, 'deltaLTRB': delta,
                     'equalWithin1e-6': all(abs(v) <= 1e-6 for v in delta),
                     'containsReferenceWithin1e-6':
                         delta[0] <= 1e-6 and delta[1] <= 1e-6
                         and delta[2] >= -1e-6 and delta[3] >= -1e-6})
    return {'inputSha256': actual['inputSha256'],
            'scope': 'Paint bounds only; not frame, timing or full-app parity',
            'referenceRuntime': reference['runtime'],
            'actualRuntime': actual['runtime'], 'cases': rows}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('wpf', type=Path)
    parser.add_argument('flutter', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    result = compare(json.loads(args.wpf.read_text()),
                     json.loads(args.flutter.read_text()))
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    exact = sum(c['equalWithin1e-6'] for c in result['cases'])
    contained = sum(c['containsReferenceWithin1e-6'] for c in result['cases'])
    print(f"{len(result['cases'])} cases: {exact} matching bounds, {contained} enclosing bounds")
    raise SystemExit(0 if exact == len(result['cases']) else 1)

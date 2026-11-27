"""Compare paired measurements; bounds equality is not pixel/frame equality."""
import json
import sys
from compare import compare


def analyze(reference, flutter):
    # Reject mismatched inputs, missing IDs and invalid bounds before pairing.
    compare(reference, flutter)
    output = {}
    for name, capture in [('wpf', reference), ('flutter', flutter)]:
        rows = {row['id']: row for row in capture['cases']}
        pairs = []
        for case_id, plain in rows.items():
            if '-plain-' not in case_id:
                continue
            repeated_id = case_id.replace('-plain-', '-repeat-')
            if repeated_id not in rows:
                raise ValueError('Missing repeated-vertex partner: ' + repeated_id)
            repeated = rows[repeated_id]
            pairs.append({
                'plain': case_id, 'repeated': repeated_id,
                'paintBoundsDelta': [b-a for a, b in zip(plain['paintBounds'], repeated['paintBounds'])],
                'pixelBoundsDelta': [b-a for a, b in zip(plain['pixelBounds'], repeated['pixelBounds'])],
            })
        if len(pairs) * 2 != len(rows):
            raise ValueError('Every case must belong to one plain/repeated pair')
        output[name] = {
            'pairCount': len(pairs),
            'changedPaintBounds': sum(any(abs(d) > 1e-6 for d in p['paintBoundsDelta']) for p in pairs),
            'changedPixelBounds': sum(any(d != 0 for d in p['pixelBoundsDelta']) for p in pairs),
            'pairs': pairs,
        }
    output['wpfPens'] = [{
        'id': row['id'], 'requestedMiterLimit': int(row['id'].rsplit('-', 1)[1]),
        'capturedPens': row['pens'],
    } for row in reference['cases']]
    output['inputSha256'] = reference['inputSha256']
    output['scope'] = 'Bounds comparisons only; not full pixel or animated-frame equality.'
    return output


if __name__ == '__main__':
    with open(sys.argv[1]) as f:
        reference = json.load(f)
    with open(sys.argv[2]) as f:
        flutter = json.load(f)
    with open(sys.argv[3], 'w') as f:
        json.dump(analyze(reference, flutter), f, indent=2)
        f.write('\n')

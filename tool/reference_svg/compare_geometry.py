"""Measure WPF flattened contour lengths against Flutter; not frame parity."""
import json
import math
import sys
from compare import compare


def flattened_length(row):
    matrix = row['flattenedTransform']
    if len(matrix) != 6 or not all(math.isfinite(x) for x in matrix):
        raise ValueError('Invalid flattened transform')
    def point(p):
        if len(p) != 2 or not all(math.isfinite(x) for x in p):
            raise ValueError('Invalid flattened point')
        x, y = p
        a, b, c, d, tx, ty = matrix
        return (a*x+c*y+tx, b*x+d*y+ty)
    total = 0.0
    for figure in row['figures']:
        first = previous = point(figure['start'])
        for segment in figure['segments']:
            for p in segment:
                current = point(p)
                total += math.dist(previous, current)
                previous = current
        if figure['closed']:
            total += math.dist(previous, first)
    return total


def compare_geometry(reference, flutter):
    compare(reference, flutter)  # Validate matching provenance and case identities.
    lookup = {r['id']: r for r in flutter['cases']}
    rows = []
    for reference_row in reference['cases']:
        row = lookup[reference_row['id']]
        lengths = row['contourLengths']
        if not all(math.isfinite(x) and x >= 0 for x in lengths):
            raise ValueError('Invalid Flutter contour lengths')
        original = flattened_length(reference_row)
        actual = sum(lengths)
        rows.append({'id': row['id'], 'wpfFlattenedLength': original,
                     'flutterContourLength': actual, 'delta': actual-original,
                     'relativeDelta': (actual-original)/original if original else None})
    return {'inputSha256': reference['inputSha256'], 'cases': rows,
            'scope': 'Length only. Equal lengths do not imply equal contours, hand positions, or pixels.'}


if __name__ == '__main__':
    with open(sys.argv[1]) as f:
        reference = json.load(f)
    with open(sys.argv[2]) as f:
        flutter = json.load(f)
    with open(sys.argv[3], 'w') as f:
        json.dump(compare_geometry(reference, flutter), f, indent=2)
        f.write('\n')

"""Compare equal arc-length samples; not original animation or raster parity."""
import json
import math
import sys
from compare import compare


def sampled_figures(row, count=101):
    if count < 2:
        raise ValueError('At least two samples required')
    matrix = row['flattenedTransform']
    if len(matrix) != 6 or not all(math.isfinite(x) for x in matrix):
        raise ValueError('Invalid transform')
    a, b, c, d, tx, ty = matrix

    def transform(p):
        if len(p) != 2 or not all(math.isfinite(v) for v in p):
            raise ValueError('Invalid point')
        x, y = p
        return (a*x+c*y+tx, b*x+d*y+ty)

    result = []
    for figure in row['figures']:
        points = [transform(figure['start'])]
        points.extend(transform(p) for segment in figure['segments'] for p in segment)
        if figure['closed']:
            points.append(points[0])
        segments = [(p, q, math.dist(p, q)) for p, q in zip(points, points[1:])
                    if p != q]
        if not segments:
            result.append([])
            continue
        total = sum(length for _, _, length in segments)
        samples = []
        for i in range(count):
            distance = total*i/(count-1)
            for index, (p, q, length) in enumerate(segments):
                if distance <= length or index == len(segments)-1:
                    fraction = min(1., max(0., distance/length))
                    samples.append([p[axis]+fraction*(q[axis]-p[axis]) for axis in (0, 1)])
                    break
                distance -= length
        result.append(samples)
    return result


def compare_positions(reference, flutter):
    compare(reference, flutter)
    lookup = {row['id']: row for row in flutter['cases']}
    rows = []
    for row in reference['cases']:
        expected = sampled_figures(row)
        actual = lookup[row['id']]['contourSamples']
        if len(expected) != len(actual):
            raise ValueError('Contour count mismatch: '+row['id'])
        errors = []
        for original, current in zip(expected, actual):
            if len(original) != len(current):
                raise ValueError('Sample count mismatch: '+row['id'])
            for p, q in zip(original, current):
                if len(q) != 2 or not all(math.isfinite(x) for x in q):
                    raise ValueError('Invalid Flutter sample')
                errors.append(math.dist(p, q))
        rows.append({'id': row['id'], 'sampleCount': len(errors),
                     'maxDistance': max(errors, default=0),
                     'rmsDistance': math.sqrt(sum(x*x for x in errors)/len(errors)) if errors else 0})
    return {'inputSha256': reference['inputSha256'], 'cases': rows,
            'scope': '101 equal arc-length positions per contour in document units. WPF flattened polyline approximation; not original frame timing or raster parity.'}


if __name__ == '__main__':
    with open(sys.argv[1]) as f:
        reference = json.load(f)
    with open(sys.argv[2]) as f:
        flutter = json.load(f)
    with open(sys.argv[3], 'w') as f:
        json.dump(compare_positions(reference, flutter), f, indent=2)
        f.write('\n')

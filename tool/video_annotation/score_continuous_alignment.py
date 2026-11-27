"""Qualify continuous captures of the authored fixture, independently of tracking.

The purple border and pink marker are measurement ground truth only. Sampling
ink near its left edge avoids the moving hand occluding a completed stroke.
Captured readbacks load playback and are not performance measurements.
"""
import argparse
import json
from pathlib import Path
import cv2
import numpy as np


def measure(frame):
    b, g, r = (frame[:, :, i].astype(float) for i in range(3))
    purple = (b-r > 30) & (r-g > 5) & (b > 90)
    ys, xs = np.nonzero(purple)
    if len(xs) < 100:
        return None
    x, y, right, bottom = xs.min(), ys.min(), xs.max(), ys.max()
    if y <= frame.shape[0] * 85 / 960 or bottom >= frame.shape[0]-2:
        return None
    marker = (r > 180) & (g < 85) & (b > 80) & (b < 190)
    marker_y = np.where(marker)[0]
    green = (g > 100) & (g > b*1.3) & (g > r*1.3)
    columns = np.arange(frame.shape[1])[None, :]
    green &= (columns >= x+12) & (columns < x+65)
    ink_y = np.where(green)[0]
    if len(marker_y) < 20 or len(ink_y) < 25:
        return None
    return {'markerY': float(np.median(marker_y)), 'inkY': float(np.median(ink_y)),
            'borderHeight': int(bottom-y+1)}


def score(directory):
    report = json.loads((directory/'validation.json').read_text())
    reference = measure(cv2.imread(str(directory/'tracked-ink-2200000.png')))
    if reference is None:
        raise ValueError('Missing independent baseline')
    baseline = reference['inkY'] - reference['markerY']
    samples, unknown = [], []
    for capture in report['continuousCaptures']:
        frame = cv2.imread(str(directory/capture['file']))
        measured = measure(frame)
        if measured is None:
            unknown.append(capture['file'])
            continue
        scale = min((1., 1.15), key=lambda value: abs(value-measured['borderHeight']/reference['borderHeight']))
        error = abs(measured['inkY']-measured['markerY']-baseline*scale)
        samples.append({**capture, **measured, 'authoredScale': scale, 'errorOutputPixels': error})
    errors = [s['errorOutputPixels'] for s in samples]
    return {'qualification': 'Continuous native texture plus shared ink captures, authored browser scroll and CSS zoom only; readback workload, not timing/performance or arbitrary content qualification',
            'qualifiedCaptures': len(samples), 'unknownCaptures': unknown,
            'scaleStates': sorted(set(s['authoredScale'] for s in samples)),
            'errorP95OutputPixels': float(np.percentile(errors,95)) if errors else None,
            'errorMaxOutputPixels': max(errors) if errors else None,
            'samples': samples,
            'passed': len(samples) >= 80 and set(s['authoredScale'] for s in samples) == {1.,1.15} and max(errors) <= 4}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = score(args.directory)
    args.output.open('x').write(json.dumps(result,indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k != 'samples'}))
    raise SystemExit(0 if result['passed'] else 1)

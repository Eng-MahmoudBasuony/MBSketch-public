"""Score the authored fixture's independent pink marker against completed ink.

Fixture colors are measurement ground truth only, never runtime target rules.
Run with the isolated OpenCV proof environment. Failed evidence remains intact.
"""
import argparse
import json
from pathlib import Path
import cv2
import numpy as np


def score(directory):
    captures = []
    for position in [2200000, 18000000, 25000000]:
        frame = cv2.imread(str(directory / f'tracked-ink-{position}.png'))
        if frame is None:
            raise ValueError('Missing captured frame.')
        blue, green, red = (frame[:, :, i].astype(float) for i in range(3))
        ink = (green > 100) & (green > blue * 1.3) & (green > red * 1.3)
        marker = (red > 180) & (green < 85) & (blue > 80) & (blue < 190)
        ink_y = np.where(ink)[0]
        marker_y = np.where(marker)[0]
        if len(ink_y) < 100 or len(marker_y) < 20:
            raise ValueError('Independent marker or ink missing.')
        captures.append(dict(timeUs=position, inkMedianY=float(np.median(ink_y)),
                             markerMedianY=float(np.median(marker_y))))
    reference = captures[0]['inkMedianY'] - captures[0]['markerMedianY']
    for capture in captures:
        capture['relativeErrorOutputPixels'] = abs(
            capture['inkMedianY'] - capture['markerMedianY'] - reference)
    maximum = max(c['relativeErrorOutputPixels'] for c in captures)
    return dict(qualification='Three paused authored-fixture frames; not continuous playback, arbitrary content or timing acceptance',
                captures=captures, maximumRelativeErrorOutputPixels=maximum,
                passed=maximum <= 3)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = score(args.directory)
    args.output.open('x').write(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
    raise SystemExit(0 if result['passed'] else 1)

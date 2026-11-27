"""Measure raster differences; differences are evidence, not a parity pass."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops
from compare import compare


def frame_path(capture_path, row):
    root = capture_path.parent.resolve()
    frame = (root / row['frameFile']).resolve()
    if not frame.is_relative_to(root):
        raise ValueError('Frame path escapes capture directory')
    return frame


def measure(expected, actual):
    if expected.size != actual.size:
        raise ValueError('Frame dimensions differ')
    # Alpha measures silhouette independently of transparent RGB payloads.
    a, b = expected.convert('RGBA').getchannel('A'), actual.convert('RGBA').getchannel('A')
    delta = ImageChops.difference(a, b)
    histogram = delta.histogram()
    mask_a, mask_b = a.point(lambda x: 255 if x > 16 else 0), b.point(lambda x: 255 if x > 16 else 0)
    return {
        'size': list(a.size),
        'alphaChangedPixels': sum(histogram[1:]),
        'alphaAbsoluteError': sum(i * n for i, n in enumerate(histogram)),
        'silhouetteChangedPixelsAbove16': ImageChops.difference(mask_a, mask_b).histogram()[255],
        'alphaDifferenceBox': delta.getbbox(),
    }


def compare_frames(reference_path, actual_path):
    reference = json.loads(reference_path.read_text())
    actual = json.loads(actual_path.read_text())
    compare(reference, actual)  # Validate schema, matching input hash, IDs and bounds.
    observed = {row['id']: row for row in actual['cases']}
    rows = []
    for row in reference['cases']:
        with Image.open(frame_path(reference_path, row)) as a, Image.open(frame_path(actual_path, observed[row['id']])) as b:
            rows.append({'id': row['id'], **measure(a, b)})
    return {'inputSha256': reference['inputSha256'],
            'scope': 'Alpha/silhouette measurements only; antialiasing can differ. No full-app parity claim.',
            'cases': rows}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reference', type=Path)
    parser.add_argument('actual', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.write_text(json.dumps(compare_frames(args.reference, args.actual), indent=2) + '\n')

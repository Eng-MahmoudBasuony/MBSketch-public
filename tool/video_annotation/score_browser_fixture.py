"""Independent colored-border ground truth for the controlled browser recording.

The trackers see only an interior text ROI. This scorer reads the fixture's
purple border; it must never be used as tracking logic or natural-video evidence.
Only complete, visible borders qualify for pixel error. Missing/clipped markers
are reported as unknown rather than assigned zero error.
"""
import argparse
import json
import hashlib
from pathlib import Path

import cv2
import numpy as np

from tracking.frames import VideoFrames
from tracking.validation import corners


def border(frame):
    rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB).astype(np.int16)
    r, g, b = cv2.split(rgb)
    # Broad hue rule tolerates recorded compression and antialiased edges.
    # The controlled page contains exactly one purple bordered target.
    ys, xs = np.nonzero((b-r > 30) & (r-g > 5) & (b > 90))
    if len(xs) < 100:
        return None
    x, y, right, bottom = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
    # Incomplete borders at viewport edges are deliberately not scored.
    if y <= 85 or bottom >= frame.shape[0]-2:
        return None
    return x, y, right-x+1, bottom-y+1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--recording', type=Path, required=True)
    parser.add_argument('--results', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    results = json.loads(args.results.read_text())
    truths, initial = {}, None
    with VideoFrames(args.recording) as source:
        for index, frame in enumerate(source):
            box = border(frame.pixels)
            if index == 0:
                if box is None:
                    raise ValueError('Initial fixture border is not fully visible')
                initial = box
            if box is None:
                truths[frame.time_us] = None
                continue
            x, y, w, h = box
            if x+w >= frame.pixels.shape[1]-2:
                # This authored fixture has exactly two CSS zoom states. Border
                # height selects their known scale without using tracker output;
                # rasterized/compressed edge thickness is not a scale estimate.
                scale = min((1., 1.15), key=lambda value: abs(value-h/initial[3]))
            else:
                scale = w / initial[2]
            matrix = np.array([[scale, 0, x-scale*initial[0]],
                               [0, scale, y-scale*initial[1]]], np.float64)
            truths[frame.time_us] = matrix
    report = {'qualification': 'Controlled browser only; independent border and authored CSS zoom states, not natural screen accuracy',
              'scorerSha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'groundTruthFrames': sum(v is not None for v in truths.values()),
              'unknownFrames': sum(v is None for v in truths.values()), 'engines': {}}
    target = corners((160, 593, 730, 35))
    for engine, cases in results['engines'].items():
        samples = cases['recording']['samples']
        errors, evaluated, valid, false = [], 0, 0, 0
        for sample in samples:
            truth = truths[sample['timeUs']]
            if truth is None:
                continue
            evaluated += 1
            if sample['transform'] is None:
                continue
            valid += 1
            predicted = cv2.transform(target[None], np.array(sample['transform']))[0]
            expected = cv2.transform(target[None], truth)[0]
            error = float(np.linalg.norm(predicted-expected, axis=1).max())
            errors.append(error)
            false += error > 4
        report['engines'][engine] = {'eligibleFrames': evaluated, 'validFrames': valid,
                                     'validCoverage': valid/evaluated,
                                     'errorP95Px': float(np.percentile(errors,95)) if errors else None,
                                     'validOver4Px': false,
                                     'errorMaxPx': max(errors) if errors else None}
    args.output.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,indent=2))


if __name__ == '__main__':
    main()

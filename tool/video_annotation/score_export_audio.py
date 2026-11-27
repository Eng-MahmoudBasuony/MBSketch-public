"""Measure edges and gain of the controlled export probe's 1–3s tone.

This is generated-fixture timing evidence, not listening acceptance or speech
quality. The probe authors a low-level tone and applies 0.5 gain. Decode with
FFmpeg; analyse actual muxed AAC, rather than the pre-encoder PCM.
"""
import argparse
import json
from pathlib import Path
import subprocess
import numpy as np


def score(path, source):
    rate = 48000
    decoded = subprocess.run([
        'ffmpeg', '-v', 'error', '-i', str(path), '-map', '0:a:0',
        '-ac', '1', '-ar', str(rate), '-f', 'f32le', 'pipe:1',
    ], check=True, stdout=subprocess.PIPE).stdout
    audio = np.frombuffer(decoded, dtype='<f4')
    def rms(start, end):
        window = audio[round(start * rate):round(end * rate)]
        if not len(window):
            raise ValueError('Missing audio window.')
        return float(np.sqrt(np.mean(window.astype(float) ** 2)))
    original = np.frombuffer(subprocess.run([
        'ffmpeg', '-v', 'error', '-i', str(source), '-ac', '1',
        '-ar', str(rate), '-f', 'f32le', 'pipe:1',
    ], check=True, stdout=subprocess.PIPE).stdout, dtype='<f4')
    reference = original[rate:3 * rate].astype(float) * .5
    expected = float(np.sqrt(np.mean(reference ** 2)))
    if expected <= 0:
        raise ValueError('Controlled source must contain a tone.')
    active = np.flatnonzero(np.abs(audio) > np.max(np.abs(reference)) * .2)
    if not len(active):
        raise ValueError('No decoded probe tone.')
    first = float(active[0] / rate)
    last = float((active[-1] + 1) / rate)
    before, during, after = rms(.3, .8), rms(1.2, 2.8), rms(3.3, 3.8)
    return dict(qualification='Controlled tone through production sandbox AAC export; not listener acceptance or arbitrary narration',
                firstSignalSeconds=first, lastSignalSeconds=last,
                startErrorMs=abs(first - 1) * 1000,
                endErrorMs=abs(last - 3) * 1000,
                beforeRms=before, duringRms=during, afterRms=after,
                expectedRms=expected, gainRelativeError=abs(during / expected - 1),
                passed=abs(first - 1) <= .04 and abs(last - 3) <= .04
                and before < expected * .01 and after < expected * .01
                and abs(during / expected - 1) <= .05)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('video', type=Path)
    parser.add_argument('--source-audio', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    result = score(args.video, args.source_audio)
    args.output.open('x').write(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
    raise SystemExit(0 if result['passed'] else 1)

"""Score prepared pencil PCM, separately from audible/native sync acceptance.

Reference decoding uses the same channel layout as the output: FFmpeg's mono
to stereo conversion uses equal-power gain per channel, not a duplicated mono
amplitude. The bounded edge guard covers the shared 15ms envelope, not a
decoder-packet-sized tail. Existing evidence is never overwritten.
"""
import argparse
import json
from pathlib import Path
import subprocess
import wave

import numpy as np


def decode(path, channels, rate):
    return np.frombuffer(subprocess.run([
        'ffmpeg', '-v', 'error', '-i', str(path), '-ac', str(channels),
        '-ar', str(rate), '-f', 'f32le', 'pipe:1',
    ], check=True, stdout=subprocess.PIPE).stdout, dtype='<f4').reshape(-1, channels)


def score(mixed, reference, rate, windows, gain):
    indices = np.arange(len(mixed)) / rate
    stable = np.zeros(len(mixed), dtype=bool)
    outside = np.ones(len(mixed), dtype=bool)
    for start, end in windows:
        stable |= (indices >= start + .05) & (indices < end - .05)
        outside &= (indices < start - .015) | (indices >= end + .015)
    if len(reference) < len(mixed):
        reference = np.pad(reference, ((0, len(mixed) - len(reference)), (0, 0)))
    expected = reference[:len(mixed)].astype(float) * gain
    energy = np.mean(expected[stable] ** 2)
    if not energy or not outside.any():
        raise ValueError('Proof requires non-silent activity and an outside interval.')
    error = float(np.sqrt(np.mean((mixed[stable] - expected[stable]) ** 2) / energy))
    # Native gain and channel conversion round PCM16 in separate stages. At
    # low pencil levels relative waveform error exaggerates <=1-count noise;
    # retain it as evidence, but qualify absolute quantization and RMS gain.
    max_error = float(np.max(np.abs(mixed[stable] - expected[stable])))
    gain_ratio = float(np.sqrt(np.mean(mixed[stable].astype(float) ** 2) / energy))
    outside_peak = float(np.max(np.abs(mixed[outside])))
    active = np.flatnonzero(np.max(np.abs(mixed), axis=1) > 2 / 32768)
    return dict(
        sampleRate=rate, channels=mixed.shape[1], windows=windows,
        outsidePeakPcm16=outside_peak * 32768,
        stableInsideRelativeRmsError=error,
        stableInsideMaxErrorPcm16=max_error * 32768,
        stableInsideGainRatio=gain_ratio,
        firstSignalSeconds=float(active[0] / rate) if len(active) else None,
        lastSignalSeconds=float((active[-1] + 1) / rate) if len(active) else None,
        passed=outside_peak <= 2 / 32768 and max_error <= 2 / 32768
        and abs(gain_ratio - 1) <= .005,
        qualification='Actual prepared PCM, channel-matched reference and 15ms outside guard. Not listening, looping, or continuous audiovisual sync acceptance.',
    )


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mix', type=Path)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--windows', type=Path, required=True)
    parser.add_argument('--gain', type=float, required=True)
    parser.add_argument('--mix-index', type=int, help='Select a recorded native mix (zero based).')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    with wave.open(str(args.mix)) as header:
        channels, rate = header.getnchannels(), header.getframerate()
    evidence = json.loads(args.windows.read_text())
    windows = (evidence if args.mix_index is None else evidence['mixes'][args.mix_index])['drawingWindows'][0]['windows']
    result = score(decode(args.mix, channels, rate), decode(args.source, channels, rate),
                   rate, windows, args.gain)
    args.output.open('x').write(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
    raise SystemExit(0 if result['passed'] else 1)

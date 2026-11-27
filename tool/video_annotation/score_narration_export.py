"""Compare a main-UI export with its saved single-narration audio settings.

Uses the established two-lane normalized mix, rather than treating the sum of
original and narration audio as an unnormalized signal. This measures exported
AAC timing/gain; it does not establish listening quality or arbitrary mixes.
"""
import argparse
import array
import json
import math
from pathlib import Path
import subprocess


def decode(arguments):
    samples = array.array('f')
    samples.frombytes(subprocess.run(
        ['ffmpeg', '-v', 'error', *arguments, '-ac', '1', '-ar', '12000',
         '-f', 'f32le', 'pipe:1'], check=True, stdout=subprocess.PIPE).stdout)
    return samples


def score(document, exported, narration):
    saved = json.loads(document.read_text())
    if len(saved['audio']) != 1 or saved['audio'][0]['clip'].get('drawingOnly'):
        raise ValueError('This proof requires one continuous narration clip.')
    placement = saved['audio'][0]
    clip = placement['clip']
    source = saved['source']
    duration = source['durationUs'] / 1_000_000
    origin = source.get('originUs', 0) / 1_000_000
    start = placement['startUs'] / 1_000_000
    original = saved['originalAudioVolume'] if source['hasAudio'] else 0
    filters = (
        f"[1:a]atrim=start={clip['trimStart']}:end={clip['trimEnd']},"
        f"asetpts=PTS-STARTPTS,volume={clip['volume']},"
        f"adelay={round(start * 1000)}:all=1[narration];"
    )
    if original > 0:
        filters += (
            f'[0:a]atrim=start={origin}:end={origin + duration},'
            f'asetpts=PTS-STARTPTS,volume={original}[original];'
            '[original][narration]amix=inputs=2:duration=longest:'
            'dropout_transition=0:normalize=1[mix];'
        )
    else:
        filters += '[narration]anull[mix];'
    filters += f'[mix]apad=whole_dur={duration}[out]'
    expected = decode(['-i', source['path'], '-i', str(narration),
                       '-filter_complex', filters, '-map', '[out]',
                       '-t', str(duration)])
    actual = decode(['-i', str(exported), '-map', '0:a:0'])
    count = min(len(expected), len(actual))
    if not count:
        raise ValueError('Export contains no decoded audio.')
    expected = expected[:count]
    actual = actual[:count]
    reference_energy = sum(value * value for value in expected)
    actual_energy = sum(value * value for value in actual)
    if reference_energy == 0 or actual_energy == 0:
        raise ValueError('Both recordings must contain audible signal.')
    correlation = sum(a * b for a, b in zip(actual, expected)) / math.sqrt(
        actual_energy * reference_energy)
    gain = math.sqrt(actual_energy / reference_energy)
    return {
        'qualification': 'Main UI exported AAC versus saved trim, position and '
                         'gain using existing normalized audio lanes; not listening acceptance.',
        'correlation': correlation,
        'rmsGainRatio': gain,
        'relativeRmsError': math.sqrt(sum((a - b) ** 2 for a, b in
                                        zip(actual, expected)) / reference_energy),
        'passed': correlation > .98 and abs(gain - 1) < .05,
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--document', type=Path, required=True)
    parser.add_argument('--export', type=Path, required=True)
    parser.add_argument('--narration', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = score(args.document, args.export, args.narration)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result))
    raise SystemExit(0 if result['passed'] else 1)

"""Package native review pairs. Keep the key outside each reviewer's folder."""
import json
import secrets
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def run(*args):
    return subprocess.check_output(['ffmpeg', '-v', 'error', '-nostdin', *args])


def audio(path):
    return run('-i', path, '-map', '0:a:0', '-c', 'copy', '-f', 'framehash',
               '-hash', 'sha256', '-')


def timeline(video, frames, duration):
    indices = [int((frames - 1) * i / 12) for i in range(1, 13)]
    select = '+'.join(f'eq(n\\,{i})' for i in indices)
    raw = run('-i', video, '-vf', f'select={select},scale=384:384:'
              'force_original_aspect_ratio=decrease,pad=384:384:(ow-iw)/2:(oh-ih)/2',
              '-fps_mode', 'passthrough', '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-')
    stride = 384 * 384 * 3
    if len(raw) != len(indices) * stride:
        raise ValueError('Incomplete sequence')
    sheet = Image.new('RGB', (4 * 384, 3 * 404))
    for i, n in enumerate(indices):
        frame = Image.frombytes('RGB', (384, 384), raw[i*stride:(i+1)*stride])
        x, y = i % 4 * 384, i // 4 * 404
        sheet.paste(frame, (x, y))
        ImageDraw.Draw(sheet).text((x+6, y+385), f'{n*duration/frames:.2f}s')
    sheet.save(video.with_suffix('.jpg'), quality=95)


def verify_pair(case):
    report = json.loads((case/'report.json').read_text())
    clips = [case/'original.mp4', case/'draft.mp4']
    for variant in ['original', 'draft']:
        check = report[variant]
        if check['status'] != 'clear' or check['decodedFrames'] != report['frames']:
            raise ValueError(f'Export failed verification in {case}')
    if audio(clips[0]) != audio(clips[1]):
        raise ValueError(f'Audio packets or timestamps changed in {case}')
    if report['expected'] is None:
        hashes = {run('-i', v, '-map', '0:v:0', '-f', 'hash', '-') for v in clips}
        if len(hashes) != 1 or report['changes'] or report['before']['issues']:
            raise ValueError(f'Invalid negative control in {case}')


def package(root, count=3):
    cases = sorted(p.parent for p in root.glob('*/report.json'))
    if len(cases) < 2:
        raise ValueError('Need at least two pairs')
    for case in cases:
        verify_pair(case)
    rng = secrets.SystemRandom()
    out = root/'review'
    out.mkdir()
    key = {}
    for judge in range(1, count+1):
        folder = out/str(judge)
        folder.mkdir()
        rng.shuffle(cases)
        sides = ['A', 'B'] * (len(cases)//2) + [rng.choice('AB')] * (len(cases)%2)
        rng.shuffle(sides)
        key[judge] = {}
        for i, (case, side) in enumerate(zip(cases, sides), 1):
            report = json.loads((case/'report.json').read_text())
            key[judge][i] = [case.name, side]
            for letter in 'AB':
                source = 'draft' if letter == side else 'original'
                video = folder/f'{i}{letter}.mp4'
                run('-i', case/f'{source}.mp4', '-map', '0:v:0', '-map', '0:a:0',
                    '-map_metadata', '-1', '-map_chapters', '-1',
                    '-c', 'copy', '-fflags', '+bitexact', video)
                timeline(video, report['frames'], report[source]['duration'])
    (root/'key.json').write_text(json.dumps(key, indent=2))


if __name__ == '__main__':
    package(Path(sys.argv[1]))

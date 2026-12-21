"""Decode complete blinded pairs into chronological pages without sampling."""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw


def properties(path):
    result = subprocess.check_output([
        'ffprobe', '-v', 'error', '-select_streams', 'v:0',
        '-show_entries', 'stream=width,height:frame=best_effort_timestamp_time',
        '-of', 'json', path,
    ])
    data = json.loads(result)
    stream = data['streams'][0]
    pts = [float(f['best_effort_timestamp_time']) for f in data['frames']]
    if not pts or any(a >= b for a, b in zip(pts, pts[1:])):
        raise ValueError(f'Invalid presentation timestamps in {path}')
    return stream['width'], stream['height'], pts


def decode(path, width, height, count):
    raw = subprocess.check_output([
        'ffmpeg', '-v', 'error', '-nostdin', '-i', path, '-map', '0:v:0',
        '-vf', f'scale={width}:{height}', '-fps_mode', 'passthrough',
        '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-',
    ])
    if len(raw) != count * width * height * 3:
        raise ValueError(f'Incomplete decode of {path}')
    return raw


def pages(left):
    right = left.with_name(left.name[:-5]+'B.mp4')
    width, height, times = properties(left)
    if properties(right) != (width, height, times):
        raise ValueError('Unequal dimensions or presentation timestamps')
    scale = 144 / max(width, height)
    w, h = round(width * scale), round(height * scale)
    stride = w*h*3
    cols, rows = 1440//(2*w+6), 1520//(h+18)
    count = rows*cols
    streams = [decode(p, w, h, len(times)) for p in (left, right)]
    folder = left.parent/left.stem[:-1]
    folder.mkdir()
    for start in range(0, len(times), count):
        end = min(start+count, len(times))
        lines = (end-start+cols-1)//cols
        sheet = Image.new('RGB', (cols*(2*w+6), lines*(h+18)), '#252931')
        labels = ImageDraw.Draw(sheet)
        for n in range(start, end):
            row, col = divmod(n-start, cols)
            x, y = col*(2*w+6), row*(h+18)
            labels.text((x, y), f'A   {n:03}   {times[n]:.3f}s')
            labels.text((x+w+2, y), 'B')
            for i, stream in enumerate(streams):
                frame = Image.frombytes('RGB', (w, h), stream[n*stride:(n+1)*stride])
                sheet.paste(frame, (x+i*(w+2), y+15))
        sheet.save(folder/f'{start:04}-{end-1:04}.jpg', quality=94)


if __name__ == '__main__':
    for file in sorted(Path(sys.argv[1]).glob('*/[0-9]*A.mp4')):
        pages(file)

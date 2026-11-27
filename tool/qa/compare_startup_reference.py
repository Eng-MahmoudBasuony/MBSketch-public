"""Compare headless/native content captures with the approved startup reference.

Pixel differences describe specific regions, not a visual or native QA verdict.
"""
import argparse
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--capture', type=Path, default=ROOT / 'artifacts/review/reference-startup/flutter-final-ar.png')
    parser.add_argument('--output', type=Path, default=ROOT / 'artifacts/review/reference-startup')
    args = parser.parse_args()
    reference = Image.open(ROOT / 'test/fixtures/startup/reference.png').convert('RGB')
    capture = Image.open(args.capture).convert('RGB')
    if capture.size != reference.size:
        raise ValueError('Content sizes must match; do not rescale a mismatched capture to hide layout differences')
    args.output.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((ROOT / 'assets/startup/reference-manifest.json').read_text())
    side = Image.new('RGB', (reference.width * 2, reference.height))
    side.paste(reference)
    side.paste(capture, (reference.width, 0))
    side.save(args.output / 'side-by-side.png')
    Image.blend(reference, capture, .5).save(args.output / 'overlay.png')
    ImageChops.difference(reference, capture).point(lambda value: min(255, value * 8)).save(args.output / 'diff-x8.png')
    regions = {**manifest['bounds'], 'background': (0, 0, 420, 941), 'full': (0, 0, *reference.size)}
    metrics = {}
    for name, bounds in regions.items():
        difference = ImageChops.difference(reference.crop(tuple(bounds)), capture.crop(tuple(bounds)))
        metrics[name] = {
            'meanAbsoluteRgbError': ImageStat.Stat(difference).mean,
            'matchingPixels': sum(pixel == (0, 0, 0) for pixel in difference.getdata()),
            'pixels': difference.width * difference.height,
            'maxAbsoluteRgbError': difference.getextrema(),
        }
    (args.output / 'comparison.json').write_text(json.dumps({
        'contentSize': list(reference.size), 'capture': str(args.capture),
        'sourceSha256': manifest['referenceSha256'], 'regions': metrics,
        'limits': ['Capture provenance determines headless versus native scope',
                   'Flattened-alpha and hidden-paper reconstruction are estimated',
                   'Extracted Arabic caption has matte/resampling residual; other locales and accessibility use live text'],
    }, indent=2) + '\n')


if __name__ == '__main__':
    main()

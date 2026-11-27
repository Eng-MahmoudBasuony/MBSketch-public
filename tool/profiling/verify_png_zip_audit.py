"""Validate audit metadata and compare actual ZIP PNGs with reencoded shared frames."""
import argparse
import json
from pathlib import Path
import shutil
from PIL import Image, ImageChops


def verify(report, evidence):
    evidence.mkdir(parents=True, exist_ok=True)
    comparisons = []
    for run in report['runs']:
        validation = run['validation']
        if run['status'] == 'success':
            assert validation['frames'] == round((run['seconds'] + .5) * 30)
            assert validation['order'] and validation['zipCRC']
            assert validation['tailHoldFrames'] == 15
        source = validation.get('evidenceFolder')
        if source:
            source = Path(source).resolve()
            assert source.name.startswith('mbsketch-png-validation-')
            for image in source.glob('*.png'):
                shutil.copyfile(image, evidence / image.name)
    for actual in sorted(evidence.glob('actual-*.png')):
        reference = evidence / actual.name.replace('actual-', 'reference-', 1)
        with Image.open(actual) as a, Image.open(reference) as b:
            extrema = ImageChops.difference(a.convert('RGBA'), b.convert('RGBA')).getextrema()
        equal = all(pair == (0, 0) for pair in extrema)
        assert equal, (actual.name, extrema)
        comparisons.append({'actual': actual.name, 'reference': reference.name,
                            'decodedReencodedReferenceExact': equal})
    return comparisons


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--report', required=True, type=Path)
    parser.add_argument('--evidence', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    result = verify(json.loads(args.report.read_text()), args.evidence)
    args.output.write_text(json.dumps(result, indent=2))
    print(f'{len(result)} decoded PNG/reference pairs match exactly')


if __name__ == '__main__':
    main()

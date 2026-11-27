"""Offline matched headless File-menu comparison, including branding assets."""
import argparse
import json
from pathlib import Path
from compare_library_catalog_captures import compare


def compare_file_menu(reference: Path, candidate: Path):
    before = json.loads((reference / 'capture-manifest.json').read_text())
    after = json.loads((candidate / 'capture-manifest.json').read_text())
    if before['assets'] != after['assets']:
        raise ValueError('Unmatched File-header branding asset bytes')
    return compare(reference, candidate)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--reference', type=Path, required=True)
    parser.add_argument('--candidate', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Fresh File-menu comparison output required')
    result = compare_file_menu(args.reference, args.candidate)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2))
    print(json.dumps({key: result[key] for key in ['status', 'captureCount', 'crossingCount', 'crossingsEqual']}))


if __name__ == '__main__':
    main()

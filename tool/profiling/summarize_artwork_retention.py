"""Summarize retained-resource census and distributions without treating RSS as a leak test."""
import argparse
import json
import math
from pathlib import Path
import statistics

MIB = 1024 * 1024

def distribution(values):
    values = sorted(values)
    if not values: return None
    def percentile(p): return values[max(0, math.ceil(len(values) * p) - 1)]
    return {'count': len(values), 'min': values[0], 'median': statistics.median(values),
            'p90': percentile(.9), 'p99': percentile(.99), 'max': values[-1]}

def summarize(paths):
    reports = [json.loads(Path(p).read_text())['artworkRetention'] for p in paths]
    phases = {}
    for name in [s['name'] for s in reports[0]['samples']]:
        rows = [next(s for s in p['samples'] if s['name'] == name) for p in reports]
        frames = [f for s in rows for f in s.get('frames') or []]
        phases[name] = {
            'artworks': [s['census']['artworks'] for s in rows],
            'decodedSources': [s['census']['decodedSources'] for s in rows],
            'fonts': [s['census']['fonts'] for s in rows],
            'cacheOnlyArtworks': [sum(e['cacheOnly'] for e in s['census']['entries']) for s in rows],
            'decodedRgbaEstimateMiB': [sum(e['rgbaEstimateBytes'] for e in s['census']['raster']) / MIB for s in rows],
            'cacheOnlyDecodedRgbaEstimateMiB': [sum(e['rgbaEstimateBytes'] for e in s['census']['raster'] if not e['required']) / MIB for s in rows],
            'pictureApproxMiB': [sum(e['pictureApproxBytes'] for e in s['census']['entries']) / MIB for s in rows],
            'artworkKeyMiChars': [s['census']['artworkKeyChars'] / MIB for s in rows],
            'fontKeyMiChars': [s['census']['fontKeyChars'] / MIB for s in rows],
            'heapMiB': [s['memory']['dartMemoryAfterGC']['heapUsage'] / MIB for s in rows],
            'externalMiB': [s['memory']['dartMemoryAfterGC']['externalUsage'] / MIB for s in rows],
            'rssMiB': [s['memory']['rssAfterGCBytes'] / MIB for s in rows],
            'sampledPeakRssMiB': [s['sampledPeakRss'] / MIB if s.get('sampledPeakRss') is not None else None for s in rows],
            'loadMs': distribution([s['loadMicros'] / 1000 for s in rows if s.get('loadMicros') is not None]),
            'buildMs': distribution([f['build'] / 1000 for f in frames]),
            'rasterMs': distribution([f['raster'] / 1000 for f in frames]),
            'frameBudgetMicros': [1e6 / p['refreshRate'] for p in reports],
            'buildOverBudget': [sum(f['build'] > 1e6 / p['refreshRate'] for f in (s.get('frames') or [])) for p, s in zip(reports, rows)],
            'rasterOverBudget': [sum(f['raster'] > 1e6 / p['refreshRate'] for f in (s.get('frames') or [])) for p, s in zip(reports, rows)],
        }
    return {'reports': [str(p) for p in paths], 'phases': phases, 'cleanup': [
        {'afterCleanup': p['afterCleanupWithReferences'], 'dropped': p['afterDroppedReferences'][-1]} for p in reports]}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reports', nargs='+', type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists(): raise SystemExit('Preserve the existing summary; use another output')
    args.output.write_text(json.dumps(summarize(args.reports), indent=2) + '\n')

if __name__ == '__main__': main()

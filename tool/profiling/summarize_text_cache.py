"""Matched text-cache distributions, with missing peak samples kept explicit."""
import argparse
import json
from pathlib import Path
import statistics
from summarize_artwork_retention import distribution
MIB = 1024 * 1024

def summarize(folder):
    labels = ['A0','A1','B1','B2','A2']
    reports = {k: json.loads((folder/(k+'.json')).read_text())['textCache'] for k in labels}
    rss = {k:json.loads((folder/(k+'-rss.json')).read_text()) for k in labels}
    reference=reports['A0']
    assert all(p['viewport']==reference['viewport'] and p['renders']==reference['renders'] for p in reports.values())
    phases={}; micro={}
    for name in [s['name'] for s in reference['loads']]:
        row={}
        for group, selected in [('reference',['A0','A1','A2']),('candidate',['B1','B2'])]:
            entries=[next(s for s in reports[k]['loads'] if s['name']==name) for k in selected]
            frames=[f for s in entries for f in s.get('frames',[])]
            peaks=[[r['bytes']/MIB for r in rss[k] if r['phase']=='load-'+name] for k in selected]
            budget=1e6/reference['viewport']['refreshRate']
            row[group]={'heapMiB':[s['memory']['usage']['heapUsage']/MIB for s in entries],
                'ownedKeyMiChars':[s['counts']['retainedOwnedKeyChars']/MIB for s in entries],
                'counts':[s['counts'] for s in entries], 'rssMiB':[s['memory']['rss']/MIB for s in entries],
                'loadMs':distribution([s['loadMicros']/1000 for s in entries if 'loadMicros' in s]),
                'buildMs':distribution([f['build']/1000 for f in frames]),
                'rasterMs':distribution([f['raster']/1000 for f in frames]),
                'frames':len(frames),'buildMisses':sum(f['build']>budget for f in frames),
                'rasterMisses':sum(f['raster']>budget for f in frames),
                'externalPeakMiB':[max(v) if v else None for v in peaks], 'externalPeakSamples':[len(v) for v in peaks]}
        row['medianHeapSavingMiB']=statistics.median(row['reference']['heapMiB'])-statistics.median(row['candidate']['heapMiB'])
        phases[name]=row
    for kind in ['normal','complex','rich','padded']:
        row={}
        for group,selected in [('reference',['A0','A1','A2']),('candidate',['B1','B2'])]:
            entries=[next(s for s in reports[k]['keys'] if s['kind']==kind) for k in selected]
            row[group]={'createMicros':distribution([v for s in entries for v in s['timesMicros']]),
                'hashMicros':distribution([v for s in entries for v in s['hashMicros']]),
                'firstHashMicros':[s['hashMicros'][0] for s in entries],
                'liveTwoKeyDeltaMiB':[ (s['withTwoKeys']['usage']['heapUsage']-s['before']['usage']['heapUsage'])/MIB for s in entries],
                'withoutGcDeltaMiB':[(s['withoutGc']['usage']['heapUsage']-s['before']['usage']['heapUsage'])/MIB for s in entries],
                'externalPeakMiB':[max([r['bytes']/MIB for r in rss[k] if r['phase']=='key-'+kind],default=None) for k in selected],
                'allocationCounters':[s['withoutGc']['allocationCounterBytes'] for s in entries]}
        micro[kind]=row
    return {'viewport':reference['viewport'],'rendersAllIdentical':True,'phases':phases,'micro':micro,
            'cleanup':{k:{'disposed':p['disposedWithReferences'],'released':p['released']} for k,p in reports.items()}}

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--folder',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);parser.add_argument('--steady',action='store_true');args=parser.parse_args()
    if args.output.exists():raise SystemExit('Preserve the previous summary')
    args.output.write_text(json.dumps((summarize_steady if args.steady else summarize)(args.folder),indent=2)+'\n')

# Kept separate from the original mixed load/start distributions; never replace them.
def summarize_steady(folder):
    labels = ['A3', 'B3', 'B4', 'A4']
    reports = {k: json.loads((folder / (k + '.json')).read_text())['textCache'] for k in labels}
    first = reports['A3']
    assert all(p['viewport'] == first['viewport'] and p['renders'] == first['renders'] for p in reports.values())
    result = {'schedule': labels, 'viewport': first['viewport'], 'rendersAllIdentical': True, 'phases': {}}
    budget = 1e6 / first['viewport']['refreshRate']
    for name in ['normal-warm', 'complex-warm']:
        result['phases'][name] = {}
        for label, report in reports.items():
            frames = next(s['frames'] for s in report['steady'] if s['name'] == name)
            result['phases'][name][label] = {
                'frames': len(frames),
                'buildMs': distribution([f['build'] / 1000 for f in frames]),
                'rasterMs': distribution([f['raster'] / 1000 for f in frames]),
                'buildMisses': sum(f['build'] > budget for f in frames),
                'rasterMisses': sum(f['raster'] > budget for f in frames),
            }
    return result

if __name__ == '__main__': main()

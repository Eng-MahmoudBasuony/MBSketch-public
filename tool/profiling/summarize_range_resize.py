"""Keep independent native resize distributions, budget exceedances and memory phases."""
import argparse
import json
from pathlib import Path
from summarize_range_controls import distribution


def summarize(folder):
    result={'runs': [], 'limits': 'Budget exceedance counts are late-work indicators, not direct dropped-display-frame counts. Both RSS samplers provide lower-bound peaks; external trace excludes forced-GC/vmmap/cleanup from resize intervals.'}
    for variant in ['before','after']:
        paths=sorted(folder.glob(f'{variant}-[123].json'))
        if len(paths)!=3: raise ValueError(f'{variant}: three independent launches required')
        for path in paths:
            data=json.loads(path.read_text())
            for scenes in [2,80]:
                for draft in [False,True]:
                    cycles=[r for r in data['rows'] if r.get('scenes')==scenes and r.get('draft')==draft and 'cycle' in r]
                    if len(cycles)!=3: raise ValueError(f'{path.name}: three cycles required per scenario')
                    frames=[f for r in cycles for f in r['frames']]
                    if not frames: raise ValueError(f'{path.name}: frame timings missing')
                    cleanup=next(r for r in data['rows'] if r.get('scenes')==scenes and 'afterDrop' in r)
                    result['runs'].append({'variant':variant,'file':path.name,'scenes':scenes,'draft':draft,
                        'environment':data['environment'],
                        'frameMs':{metric:distribution([f[metric]/1000 for f in frames]) for metric in ['buildUs','rasterUs','totalUs','vsyncOverheadUs']},
                        'budgetCounts':{str(b):{metric:sum(f[metric]>b for f in frames) for metric in ['buildUs','rasterUs','totalUs']} for b in [8333,16667]},
                        'elapsedMs':[r['elapsedMs'] for r in cycles],
                        'buildCounts':[r['buildCounts'] for r in cycles],
                        'nativeStates':[{'before':r['nativeBefore'],'after':r['nativeAfter']} for r in cycles],
                        'sampledPeakRssMiB':[r['sampledPeakRss']/1048576 for r in cycles],
                        'externalSampledPeakRssMiB':[r['externalSampledPeakRss']/1048576 if 'externalSampledPeakRss' in r else None for r in cycles],
                        'externalSampleCount':[r.get('externalSampleCount') for r in cycles],
                        'sameIsolateSamplerTicks':[r.get('sameIsolateSamplerTicks') for r in cycles],
                        'matchedDisplayVerified':all(all(v==2 for v in r.get('observedDprs',[])) and all(v==120 for v in r.get('observedRefreshRates',[])) and len(set(r.get('observedDisplayIds',[])))==1 for r in cycles) if all('observedDprs' in r for r in cycles) else None,
                        'memoryRegions':[r for r in data['rows'] if r.get('scenes')==scenes and ('vmmapExitCode' in r or 'vmmapError' in r)],
                        'heapMiB':{phase:[r[phase]['usage']['heapUsage']/1048576 for r in cycles] for phase in ['before','after']},
                        'externalMiB':{phase:[r[phase]['usage']['externalUsage']/1048576 for r in cycles] for phase in ['before','after']},
                        'cleanup':cleanup,
                        'geometryVerified':all(r['observedLogicalSizes']==[[w,820.0] for w in data['environment']['widthsLogical']] for r in cycles),
                        'invariants':cycles[0]['invariants'] if cycles else None})
    return result

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    a.output.write_text(json.dumps(summarize(a.folder),indent=2))

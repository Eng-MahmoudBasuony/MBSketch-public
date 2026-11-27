"""Summarize matched Profile runs without hiding individual runs or worst frames."""
import argparse
import json
from pathlib import Path
import statistics

def distribution(values):
    v=sorted(values)
    def p(q): return v[min(len(v)-1,int((len(v)-1)*q))] if v else None
    return {'n':len(v),'mean':statistics.mean(v) if v else None,'p50':p(.5),'p90':p(.9),'p99':p(.99),'max':max(v) if v else None}

def summarize(folder):
    result={'runs':[]}
    for kind in ['before','after']:
        for path in sorted(folder.glob(f'profile-{kind}-[123].json')):
            data=json.loads(path.read_text())
            for scenes in [2,80]:
                cycles=[r for r in data['rows'] if r.get('scenes')==scenes and 'cycle' in r]
                frames=[f for r in cycles for f in r['frames']]
                result['runs'].append({'variant':kind,'file':path.name,'scenes':scenes,
                    'environment':data['environment'],
                    'buildMs':distribution([f['buildUs']/1000 for f in frames]),
                    'rasterMs':distribution([f['rasterUs']/1000 for f in frames]),
                    'buildOver8_333ms':sum(f['buildUs']>8333 for f in frames),
                    'rasterOver8_333ms':sum(f['rasterUs']>8333 for f in frames),
                    'buildOver16_667ms':sum(f['buildUs']>16667 for f in frames),
                    'rasterOver16_667ms':sum(f['rasterUs']>16667 for f in frames),
                    'elapsedMs':[r['elapsedMs'] for r in cycles],
                    'counts':[r['buildCounts'] for r in cycles],
                    'sampledPeakRssMiB':[r['sampledPeakRss']/1048576 for r in cycles],
                    'heapMiB':{phase:[r[phase]['usage']['heapUsage']/1048576 for r in cycles]
                        for phase in ['before','after','afterDisposeWithStoreRef','afterDrop']},
                    'externalMiB':{phase:[r[phase]['usage']['externalUsage']/1048576 for r in cycles]
                        for phase in ['before','after','afterDisposeWithStoreRef','afterDrop']}})
    return result

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('folder',type=Path);p.add_argument('output',type=Path);a=p.parse_args()
    a.output.write_text(json.dumps(summarize(a.folder),indent=2))

"""Inspect the controlled export's second pen stroke and silent rest intervals.

The authored proof has a timing tone at 1-3 seconds, so only rest intervals after
that tone qualify silence. This checks actual AAC and every decoded export frame
with an independent fixture marker; it is not subjective listening acceptance.
"""
import argparse
import json
from pathlib import Path
import subprocess
import cv2
import numpy as np
from score_continuous_alignment import measure


def score(video):
    rate = 48000
    audio = np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',str(video),'-ac','1','-ar',str(rate),'-f','f32le','pipe:1'],stdout=subprocess.PIPE,check=True).stdout,dtype='<f4')
    rests = []
    for start,end in [(0,.35),(3.1,16.25),(18.15,29.9)]:
        samples = audio[round(start*rate):round(end*rate)]
        rests.append({'start':start,'end':end,'peak':float(np.max(np.abs(samples))),'rms':float(np.sqrt(np.mean(samples*samples)))})
    active = audio[round(16.2*rate):round(18.2*rate)]
    indices = np.flatnonzero(np.abs(active) > 2/32768)
    if len(indices) == 0:
        raise ValueError('Second hand stroke has no drawing sound')
    first,last = 16.2+indices[0]/rate,16.2+(indices[-1]+1)/rate
    capture = cv2.VideoCapture(str(video))
    errors,scales,unknown = [],set(),0
    baseline = None
    try:
        while True:
            ready,frame = capture.read()
            if not ready: break
            time = capture.get(cv2.CAP_PROP_POS_MSEC)/1000
            if time < 2: continue  # Qualify the completed green mark only.
            result = measure(frame)
            if result is None:
                unknown += 1
                continue
            if baseline is None: baseline = result
            scale = min((1.,1.15),key=lambda v:abs(v-result['borderHeight']/baseline['borderHeight']))
            scales.add(scale)
            errors.append(abs(result['inkY']-result['markerY']-(baseline['inkY']-baseline['markerY'])*scale))
    finally:
        capture.release()
    return {'qualification': __doc__.strip(), 'silentIntervals':rests,
            'secondStrokeSignalStart':float(first),'secondStrokeSignalEnd':float(last),
            'startErrorMs':float(abs(first-16.3)*1000),'endErrorMs':float(abs(last-18.1)*1000),
            'qualifiedExportFrames':len(errors),'unknownFrames':unknown,'scaleStates':sorted(scales),
            'alignmentP95Pixels':float(np.percentile(errors,95)),'alignmentMaxPixels':max(errors),
            'passed':all(r['peak']<=2/32768 for r in rests) and abs(first-16.3)<.04 and abs(last-18.1)<.04 and len(errors)>700 and scales=={1.,1.15} and max(errors)<=4}


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('video',type=Path)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    result=score(args.video)
    args.output.open('x').write(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result))
    raise SystemExit(0 if result['passed'] else 1)

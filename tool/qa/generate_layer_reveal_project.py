"""Generate deterministic disposable layer navigation projects; no user inputs."""
import argparse
import hashlib
import json
from pathlib import Path


def project(count=300):
    graphics = []
    for i in range(count):
        color = '#808080'
        x, y, width, height = 450, 400, 12, 12
        name = f'{i:03d} Layer navigation QA'
        if i == 0:
            x, y, width, height, color = 40, 60, 140, 90, '#ed5151'
            name = '000 Bottom group member - red'
        elif i == 1:
            x, y, width, height, color = 40, 200, 140, 70, '#efa340'
            name = '001 Other group member - orange'
        elif i == count // 2:
            x, y, width, height, color = 420, 140, 120, 80, '#367dda'
            name = f'{i:03d} Middle target - blue'
        elif i == count - 1:
            x, y, width, height, color = 730, 60, 140, 90, '#349447'
            name = f'{i:03d} Top target - green'
        svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="140" height="90">'
               f'<rect width="140" height="90" rx="12" fill="{color}"/></svg>')
        graphics.append({'$type':'drawing', 'FlutterId':f'qa-layer-{i}',
                         'Name':name,'SVGText':svg,'X':x,'Y':y,'Width':width,
                         'Height':height,'Duration':0.1,'Delay':0,
                         'GroupId':'qa-pair' if i < 2 else None,
                         'IsVisible':True,'IsLocked':False})
    return {'FlutterSchema':1,'FlutterId':f'qa-layer-project-{count}',
            'Title':f'Layer reveal QA - {count} layers',
            'Settings':{'MBSketchBackground':'quietPaper','MBSketchShowBrand':False},
            'Scenes':[{'FlutterId':'qa-layer-main','Name':'Layer navigation',
                       'Graphics':graphics,'CameraEffects':[]},
                      {'FlutterId':'qa-layer-other','Name':'Other QA scene',
                       'Graphics':[dict(graphics[-1],FlutterId='qa-other-graphic')],
                       'CameraEffects':[]}]}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--count',type=int,default=300)
    args=parser.parse_args()
    if args.output.exists() or not 3 <= args.count <= 2000:
        raise ValueError('Fresh output and a bounded QA count are required')
    args.output.parent.mkdir(parents=True,exist_ok=True)
    data=json.dumps(project(args.count),ensure_ascii=False,indent=2).encode('utf-8')
    args.output.write_bytes(data)
    print(json.dumps({'path':str(args.output.resolve()),'sha256':hashlib.sha256(data).hexdigest(),'count':args.count}))

if __name__=='__main__':
    main()

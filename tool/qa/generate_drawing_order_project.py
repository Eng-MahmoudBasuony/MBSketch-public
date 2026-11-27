"""Disposable mixed artwork fixture, generated entirely from repo fonts and QA SVGs."""
import argparse,base64,hashlib,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
 if a.output.exists():raise ValueError('Preserve earlier fixtures')
 graphics=[]
 def add(id,name,x,y,w,h,svg=None,text=None,group=None,hidden=False,locked=False,font=None):
  g={'$type':'drawing' if text is None else 'text','FlutterId':id,'Name':name,'X':x,'Y':y,'Width':w,'Height':h,'Duration':0.8,'Delay':0.1,'IsVisible':not hidden,'IsLocked':locked,'GroupId':group,'SVGText':svg,'RawText':text,'SelectedFontSize':32,'SelectedColorHex':'#ff202020'}
  if font:g.update(SelectedFontFamilyString=font,FlutterFontData=base64.b64encode((ROOT/'assets/fonts'/f'{font}-Regular.ttf').read_bytes()).decode())
  graphics.append(g)
 add('english','English text',60,55,320,65,text='Drawing order',font='Inter')
 add('arabic','نص عربي',500,55,350,65,text='ترتيب الرسم',font='Tajawal')
 add('arrow','Arrow →',80,190,220,70,svg='<svg width="220" height="70"><path d="M10 35H200M170 10L200 35L170 60" fill="none" stroke="#3366cc" stroke-width="8"/></svg>',group='pair')
 add('frame','White frame',420,170,220,110,svg='<svg width="220" height="110"><rect x="4" y="4" width="210" height="100" fill="white" stroke="black" stroke-width="6"/></svg>',group='pair')
 add('hidden','Hidden stays in its slot',40,400,100,60,svg='<svg width="100" height="60"><rect width="100" height="60" fill="red"/></svg>',hidden=True)
 add('red','Red overlap',670,310,150,130,svg='<svg width="150" height="130"><rect width="150" height="130" fill="red"/></svg>')
 add('blue','Blue translucent (locked)',720,350,150,130,svg='<svg width="150" height="130"><rect width="150" height="130" fill="blue" fill-opacity="0.5"/></svg>',locked=True)
 data={'FlutterSchema':1,'FlutterId':'drawing-order-qa','Title':'Drawing order QA only','Settings':{'MBSketchShowBrand':False},'Scenes':[{'FlutterId':'drawing-order-scene','Name':'Drawing order QA','Graphics':graphics,'CameraEffects':[],'FlutterHoldDuration':0.5},{'FlutterId':'other-qa-scene','Name':'Other QA scene','Graphics':[dict(graphics[0],FlutterId='other-english')],'CameraEffects':[]}]}
 a.output.parent.mkdir(parents=True,exist_ok=True);b=json.dumps(data,ensure_ascii=False,indent=2).encode();a.output.write_bytes(b);print(json.dumps({'path':str(a.output.resolve()),'sha256':hashlib.sha256(b).hexdigest()}))
if __name__=='__main__':main()

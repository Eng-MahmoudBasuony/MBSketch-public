from PIL import Image,ImageDraw,ImageFilter
from pathlib import Path
import json,hashlib,math,shutil
import argparse
parser=argparse.ArgumentParser(description='Extract separate startup layers from the approved flattened reference; alpha is estimated.')
parser.add_argument('source', nargs='?', default='test/fixtures/startup/reference.png')
args=parser.parse_args()
src=Path(args.source)
im=Image.open(src).convert('RGB');pix=im.load();out=Path('assets/startup');out.mkdir(exist_ok=True)
fixture=Path('test/fixtures/startup/reference.png');fixture.parent.mkdir(parents=True,exist_ok=True);
if src.resolve()!=fixture.resolve():shutil.copy2(src,fixture)
regions={'logo':(459,282,1195,522),'pencil':(1068,485,1268,614),'stroke':(480,530,1080,602),'caption':(670,616,1005,675)}
mask=Image.new('L',im.size);mp=mask.load();layers={}
for name,box in regions.items():
 layer=Image.new('RGBA',(box[2]-box[0],box[3]-box[1]));lp=layer.load()
 for y in range(box[1],box[3]):
  for x in range(box[0],box[2]):
   r,g,b=pix[x,y];bg=pix[x%420,y]
   bright=max(r,g,b)>55
   # The logo crop overlaps the pencil bbox in the flattened source.
   # No pencil pixels may remain in the stationary logo.
   if name=='logo' and x>=1068 and y>=485:bright=False
   if name=='stroke':bright=b-g>16 and r>45
   if name=='pencil':
    # Exclude the adjoining purple line from the moving pencil layer.
    if x<1088 and y>571 and b-g>16:bright=False
    # Graphite tip is dark but part of the pencil, not the paper.
    if 1074<=x<=1095 and 560<=y<=579 and max(r,g,b)-min(r,g,b)<12 and max(r,g,b)>40:bright=True
   ellipse=max(0,1-((x-1150)/95)**2-((y-583)/22)**2)
   shadow=name=='pencil' and ellipse>0 and max(r,g,b)<24
   if not(bright or shadow):continue
   if shadow:
    alpha=max((bg[i]-(r,g,b)[i])/max(1,bg[i]) for i in range(3));alpha=max(0,min(1,alpha))*min(1,ellipse*4)
    if alpha<.015:continue
   else:
    # Opaque interiors retain source RGB. Only dim antialiased edge pixels
    # require an estimated matte; flattened RGB has no original alpha channel.
    alpha=1 if max(r,g,b)>100 else max(.05,min(1,(max(r,g,b)-max(bg))/max(1,100-max(bg))))
    alpha=max(alpha,max(max(0,(r,g,b)[i]-bg[i])/max(1,255-bg[i]) for i in range(3)))
   rgb=tuple(max(0,min(255,round(((r,g,b)[i]-(1-alpha)*bg[i])/alpha))) for i in range(3))
   lp[x-box[0],y-box[1]]=(*rgb,round(alpha*255));mp[x,y]=255
 layer.save(out/f'{name}.png');layers[name]=layer
# Remove every foreground component from the independent background. Content
# hidden by the flattened foreground is reconstructed from an unobstructed
# texture strip, not claimed to be recoverable original paper pixels.
# Remove the entire pencil/shadow footprint from stationary paper, including
# dark pixels indistinguishable from paper by luminance. Reconstructing hidden
# texture is unavoidable for this flattened source; feather the outside edge.
ImageDraw.Draw(mask).rectangle((1060,485,1270,625),fill=255)
removed=mask.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(1));rm=removed.load();background=im.copy();bp=background.load()
for y in range(im.height):
 for x in range(im.width):
  if rm[x,y]:
   weight=rm[x,y]/255
   bp[x,y]=tuple(round(pix[x%420,y][i]*weight+pix[x,y][i]*(1-weight)) for i in range(3))
background.save(out/'paper.png')
points=[]
for x in range(487,1074,18):
 ys=[y for y in range(532,602) if pix[x,y][2]-pix[x,y][1]>20 and pix[x,y][0]>65]
 if ys:points.append([x,sum(ys)/len(ys)])
points=[points[0],*points[1:],[1076,578]]
manifest={'referenceSha256':hashlib.sha256(src.read_bytes()).hexdigest(),'referenceSize':list(im.size),'bounds':{k:list(v) for k,v in regions.items()},'tip':[1076,578],'pathPoints':points,'sampling':'palette-sampling.json','matteLimit':'Flattened RGB; dim antialias and pencil shadow transparency are estimated. Hidden paper pixels are reconstructed from unobstructed left texture. No 100% original-alpha claim.','originalFixtureRuntimeAsset':False,'assets':{str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in out.glob('*.png')}}
(out/'reference-manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps({'assets':manifest['assets'],'pathPoints':points,'limits':manifest['matteLimit']},indent=2))

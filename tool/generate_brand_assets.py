from PIL import Image,ImageDraw,ImageChops
from pathlib import Path
import json
r=Path(__file__).resolve().parents[1];a=r/'assets/branding'
logo=Image.open(r/'assets/startup/logo-rounded.png').convert('RGBA')
mb=logo.crop((9,70,279,202));pencil=Image.open(r/'assets/startup/pencil.png').convert('RGBA')
# Launcher-only crop excludes the adjacent stroke fragments and original shadow.
# Opening pencil pixels and its animation remain untouched.
mask=Image.new('L',pencil.size)
ImageDraw.Draw(mask).polygon([(4,94),(27,70),(48,48),(133,9),(145,8),(154,19),(159,34),(154,41),(57,86)],fill=255)
pencil.putalpha(ImageChops.multiply(pencil.getchannel('A'),mask))
# Launcher symbol reuses the actual rounded MB and approved pencil.
symbol=Image.new('RGBA',(1024,1024));symbol.alpha_composite(mb.resize((792,387),Image.Resampling.LANCZOS),(116,260));symbol.alpha_composite(pencil.resize((420,271),Image.Resampling.LANCZOS),(540,590))
symbol.save(a/'mbsketch-symbol.png')
icon=Image.new('RGB',(1024,1024),(29,29,29));icon.paste(symbol,(0,0),symbol);icon.save(a/'launcher.png')

tile_mask=Image.new('L',(1024,1024))
ImageDraw.Draw(tile_mask).rounded_rectangle((64,64,960,960),radius=200,fill=255)
desktop_icon=Image.new('RGBA',(1024,1024))
desktop_icon.paste(icon,(0,0),tile_mask)
for p in (r/'macos/Runner/Assets.xcassets/MBSketchIcon.appiconset').glob('*.png'):
 n=int(p.stem.split('_')[-1]);desktop_icon.resize((n,n),Image.Resampling.LANCZOS).save(p)
cat=r/'ios/Runner/Assets.xcassets/AppIcon.appiconset';data=json.loads((cat/'Contents.json').read_text())
for row in data['images']:
 if 'filename' in row:
  n=round(float(row['size'].split('x')[0])*float(row['scale'][:-1]));icon.resize((n,n),Image.Resampling.LANCZOS).save(cat/row['filename'])
for density,n in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:icon.resize((n,n),Image.Resampling.LANCZOS).save(r/f'android/app/src/main/res/mipmap-{density}/ic_launcher.png')
# PWA maskable icons keep the entire mark inside the standard 80% safe circle.
maskable_icon=Image.new('RGB',(1024,1024),(29,29,29))
maskable_symbol=symbol.resize((768,768),Image.Resampling.LANCZOS)
maskable_icon.paste(maskable_symbol,(128,128),maskable_symbol)
for p in (r/'web/icons').glob('*.png'):
 n=int(p.stem.split('-')[-1]);source=maskable_icon if 'maskable' in p.stem else icon
 source.resize((n,n),Image.Resampling.LANCZOS).save(p)
icon.resize((32,32),Image.Resampling.LANCZOS).save(r/'web/favicon.png')
desktop_icon.save(r/'windows/runner/resources/app_icon.ico',sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
print('Updated application symbol and all platform launcher sizes; personal artwork is independent')

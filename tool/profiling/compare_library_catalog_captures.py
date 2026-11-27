"""Offline comparison of matched headless W1.2 catalog capture manifests."""
import argparse,json,pathlib,hashlib

def compare(reference,candidate):
 before=json.loads((reference/'capture-manifest.json').read_text());after=json.loads((candidate/'capture-manifest.json').read_text())
 for field in ['protocol','dpr','fonts','matrix']:
  if before[field]!=after[field]:raise ValueError('Unmatched capture conditions: '+field)
 for folder,manifest in [(reference,before),(candidate,after)]:
  for row in manifest['captures']:
   image=folder/(row['name']+'.png')
   if hashlib.sha256(image.read_bytes()).hexdigest()!=row['pngSha256']:raise ValueError('PNG bytes do not match manifest: '+row['name'])
 left={row['name']:row for row in before['captures']};right={row['name']:row for row in after['captures']}
 if left.keys()!=right.keys():raise ValueError('Capture names/count differ')
 results=[]
 for name in sorted(left):
  a,b=left[name],right[name]
  results.append({'name':name,'geometryEqual':a['geometry']==b['geometry'],'rgbaEqual':a['rgbaSha256']==b['rgbaSha256'],'pngEqual':a['pngSha256']==b['pngSha256'],'observationsEqual':a['observations']==b['observations']})
 crossings_equal=before.get('crossings',[])==after.get('crossings',[])
 return {'status':'matched'if crossings_equal and all(row['geometryEqual']and row['rgbaEqual']and row['observationsEqual']for row in results)else'different','captureCount':len(results),'crossingsEqual':crossings_equal,'crossingCount':len(before.get('crossings',[])),'results':results,'scope':'Headless widget raster only; no native keyboard/window/platform or performance claim'}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=pathlib.Path,required=True);p.add_argument('--candidate',type=pathlib.Path,required=True);p.add_argument('--output',type=pathlib.Path,required=True);a=p.parse_args()
 if a.output.exists():raise ValueError('Fresh comparison output required')
 result=compare(a.reference,a.candidate);a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(result,indent=2));print(json.dumps({'status':result['status'],'captureCount':result['captureCount']}))
if __name__=='__main__':main()

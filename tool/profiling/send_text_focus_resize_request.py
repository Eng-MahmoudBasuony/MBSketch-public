"""Write one QA resize request; never launches, activates, retries or sends input."""
import argparse,json,os,pathlib,time,re,uuid

def send(manifest_path,width):
 manifest=json.loads(manifest_path.read_text())
 directory=pathlib.Path(manifest['commandDirectory'])
 bundle=manifest.get('bundleIdentifier','com.mbsketch.focusqa.focusResizeQa')
 if not re.fullmatch(r'com\.mbsketch\.focusqa\.focusResizeQa(?:\.r[0-9a-f]{12})?',bundle):raise ValueError('Unexpected QA bundle identity')
 if 'bundleIdentifier' in manifest:
  route_id=manifest['routeID']
  try: canonical=str(uuid.UUID(route_id))
  except (ValueError,TypeError,AttributeError):raise ValueError('Expected canonical QA route UUID')
  if canonical!=route_id:raise ValueError('Expected canonical QA route UUID')
 expected=pathlib.Path.home()/'Library/Containers'/bundle/'Data/Library/Application Support/FocusResizeQA'/manifest['routeID']
 if directory != expected:raise ValueError('Unexpected QA command directory')
 ready=json.loads((directory/'ready.json').read_text())
 if ready['routeID']!=manifest['routeID'] or pathlib.Path(ready['directory'])!=directory:raise ValueError('Ready identity mismatch')
 if 'bundleIdentifier'in manifest and ready.get('bundleIdentifier')!=bundle:raise ValueError('Ready bundle mismatch')
 os.kill(int(ready['pid']),0) # Existence only; does not prove foreground or correct window.
 prior=directory/'request.json'; sequence=1
 if prior.exists():
  old=json.loads(prior.read_text());sequence=old['sequence']+1
  observations=directory/'observations.jsonl'
  records=[json.loads(line)for line in observations.read_text().splitlines()]if observations.exists()else[]
  matching=[r for r in records if r.get('sequence')==old['sequence']]
  if not matching or matching[-1]['status']!='width-observed':raise ValueError('Previous request unacknowledged/rejected; stop, no automatic retry')
 if sequence>64:raise ValueError('QA request limit reached')
 if width not in (560,1360):raise ValueError('Unsupported width')
 payload={'sequence':sequence,'width':width,'epochUs':time.time_ns()//1000}
 temporary=directory/'request.new'
 with temporary.open('x')as file:json.dump(payload,file)
 os.replace(temporary,prior)
 print(json.dumps({'submitted':payload,'observations':str(directory/'observations.jsonl'),'warning':'Submission is not proof of actual resize/input continuity'}))

def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--manifest',type=pathlib.Path,required=True);p.add_argument('--width',type=int,choices=[560,1360],required=True)
 a=p.parse_args();send(a.manifest,a.width)
if __name__=='__main__':main()

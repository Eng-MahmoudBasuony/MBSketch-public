"""Read-only external whole-process RSS sampler. Start before a CUA QA launch."""
import argparse
import json
import time
from pathlib import Path
import subprocess

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepared', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise ValueError('Preserve attempts; fresh sampler output required')
    info = json.loads(args.prepared.read_text())
    container = Path(info['container'])
    if '/Library/Containers/com.mbsketch.layerprofile.' not in str(container):
        raise ValueError('Not an isolated QA container')
    started = time.time()
    deadline = started + 480
    args.output.mkdir(parents=True)
    ready = None
    with (args.output/'rss.jsonl').open('w', buffering=1) as stream:
        while time.time() < deadline:
            if ready is None:
                for path in container.rglob('profile-ready.json'):
                    if path.stat().st_mtime >= started:
                        ready = json.loads(path.read_text())
                        report_path = Path(ready['report']).resolve()
                        if container.resolve() not in report_path.parents:
                            raise ValueError('Report outside isolated container')
                        command = subprocess.check_output(['ps','-p',str(int(ready['pid'])),'-o','command='],text=True)
                        if str(Path(info['bundle'])/'Contents/MacOS/LayerProfileQA') not in command:
                            raise ValueError('PID does not identify prepared QA bundle')
                        (args.output/'ready.json').write_text(json.dumps(ready,indent=2)+'\n')
                        break
            if ready is not None:
                now = time.time()
                result = subprocess.run(['ps','-p',str(int(ready['pid'])),'-o','rss='], capture_output=True,text=True)
                if not result.stdout.strip():
                    report = Path(ready['report'])
                    if report.exists(): (args.output/'profile-at-stop.jsonl').write_text(report.read_text())
                    raise RuntimeError('QA process ended before completion; preserve attempt')
                stream.write(json.dumps({'epochUs':int(now*1000000),'rssKiB':int(result.stdout.strip()),'pid':ready['pid']})+'\n')
                report = Path(ready['report'])
                content = report.read_text() if report.exists() else ''
                rows = content.splitlines()
                parsed = []
                for index, row in enumerate(rows):
                    try: parsed.append(json.loads(row))
                    except json.JSONDecodeError:
                        if index == len(rows)-1 and not content.endswith('\n'): continue
                        raise ValueError('Malformed complete evidence line')
                terminal = next((row for row in reversed(parsed) if row.get('phase') in ['complete','failure']), None)
                if terminal is not None:
                    (args.output/'profile.jsonl').write_text(report.read_text())
                    (args.output/'terminal.json').write_text(json.dumps(terminal,indent=2)+'\n')
                    print(json.dumps({'output':str(args.output),'terminal':terminal['phase']}))
                    return
            time.sleep(.1)
    raise RuntimeError('Readiness/scenario timed out; preserve attempt')

if __name__ == '__main__':
    main()

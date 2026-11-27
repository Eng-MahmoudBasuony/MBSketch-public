"""Submit one atomic BEGIN after computer-use setup ends; no launch, focus or retry."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import time
import uuid


def send(prepared_path, ready_path):
    manifest = json.loads(prepared_path.read_text())
    bundle_id = manifest['bundleId']
    if not re.fullmatch(r'com\.mbsketch\.layerprofile\.r[0-9a-f]{12}', bundle_id):
        raise ValueError('Unexpected private Profile identity')
    route = manifest['startRoute']
    if str(uuid.UUID(route)) != route:
        raise ValueError('Expected canonical start UUID')
    nonce = manifest['startNonce']
    if not re.fullmatch(r'[0-9a-f]{64}', nonce):
        raise ValueError('Expected fresh start nonce')
    container = Path.home() / 'Library/Containers' / bundle_id / 'Data'
    if Path(manifest['container']) != container:
        raise ValueError('Unexpected private Profile container')
    if ready_path.name != 'profile-start-ready.json' or ready_path.is_symlink():
        raise ValueError('Unexpected BEGIN readiness file')
    canonical_ready = ready_path.resolve(strict=True)
    if container.resolve(strict=True) not in canonical_ready.parents:
        raise ValueError('BEGIN readiness escaped the private container')
    if ready_path.stat().st_size > 8192:
        raise ValueError('Oversized BEGIN readiness')
    ready = json.loads(ready_path.read_text())
    now = time.time_ns() // 1000
    if type(ready.get('epochUs')) is not int or not 0 <= now - ready['epochUs'] <= 120_000_000:
        raise ValueError('Stale/future BEGIN readiness; stop without retry')
    for key, expected in [('bundleId', bundle_id), ('sourceCommit', manifest['sourceCommit']),
                          ('routeId', route), ('nonce', nonce)]:
        if ready.get(key) != expected:
            raise ValueError('BEGIN readiness identity mismatch: ' + key)
    if not re.fullmatch(r'[0-9a-f]{40}', manifest['sourceCommit']):
        raise ValueError('Expected frozen full commit SHA')
    support = ready_path.parent
    expected_paths = {'support': support, 'report': support / 'profile.jsonl',
                      'beginPath': support / 'profile-begin.json',
                      'consumedPath': support / 'profile-begin-consumed.json'}
    for key, expected in expected_paths.items():
        if Path(ready.get(key, '')) != expected:
            raise ValueError('Unexpected BEGIN path: ' + key)
    pid = ready.get('pid')
    if type(pid) is not int or pid <= 0:
        raise ValueError('Expected actual QA PID')
    bundle = Path(manifest['bundle'])
    if bundle.name != 'LayerProfileQA.app':
        raise ValueError('Unexpected prepared Profile executable')
    executable = str(bundle / 'Contents/MacOS/LayerProfileQA')
    command = subprocess.check_output(['ps', '-p', str(pid), '-o', 'command='], text=True).strip()
    if command != executable and not command.startswith(executable + ' '):
        raise ValueError('PID is not the prepared QA executable')
    request = expected_paths['beginPath']
    consumed = expected_paths['consumedPath']
    if request.exists() or request.is_symlink() or consumed.exists() or consumed.is_symlink():
        raise ValueError('BEGIN already submitted/consumed; no retries')
    payload = {'action': 'BEGIN', 'pid': pid, 'bundleId': bundle_id,
               'sourceCommit': manifest['sourceCommit'], 'routeId': route,
               'nonce': nonce, 'readyEpochUs': ready['epochUs'], 'epochUs': now}
    temporary = support / 'profile-begin.new'
    # Exclusive temporary creation plus atomic link publishes a complete file
    # without overwriting a concurrent BEGIN. Unlike replace, link fails if the
    # destination exists. Both paths are in the same private support directory.
    with temporary.open('x') as stream:
        json.dump(payload, stream)
        stream.flush()
        os.fsync(stream.fileno())
    os.link(temporary, request)
    temporary.unlink()
    print(json.dumps({'submitted': 'BEGIN', 'pid': pid, 'routeId': route,
                      'epochUs': now, 'report': ready['report'],
                      'warning': 'Submission is not acceptance; require start-accepted and stable environment.'}))
    return payload


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepared', type=Path, required=True)
    parser.add_argument('--ready', type=Path, required=True)
    args = parser.parse_args()
    send(args.prepared, args.ready)


if __name__ == '__main__':
    main()

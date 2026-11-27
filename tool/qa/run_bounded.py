"""Run a CLI QA command with owned-process cleanup and explicit resource limits.

This is an external test guard, not an application performance fix. It never
changes system settings, deletes artifacts or kills pre-existing processes.
Launchd-owned GUI apps require their own explicit ownership guard.
"""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import time


def processes():
    result = subprocess.check_output(['ps', '-axo', 'pid=,ppid=,pgid=,rss=,comm='], text=True)
    rows = {}
    for line in result.splitlines():
        fields = line.split(None, 4)
        if len(fields) == 5:
            pid, parent, group, rss = map(int, fields[:4])
            rows[pid] = {'parent': parent, 'group': group, 'rssKiB': rss, 'executable': fields[4]}
    return rows


def physical_footprint(pid):
    if platform.system() != 'Darwin':
        return None
    try:
        result = subprocess.run(['vmmap', '-summary', str(pid)], capture_output=True, text=True, timeout=1.5)
    except subprocess.TimeoutExpired:
        return None
    match = re.search(r'^Physical footprint:\s*([\d.]+)([KMGT]?)', result.stdout, re.M)
    if not match:
        return None
    return int(float(match[1]) * 1024 ** (' KMGT'.index(match[2]) if match[2] else 0))


def system_memory():
    """Read native pressure, never simulate pressure or alter system settings."""
    if platform.system() != 'Darwin':
        raise RuntimeError('Native system-pressure guard requires macOS')
    level = int(subprocess.check_output(
        ['sysctl', '-n', 'kern.memorystatus_vm_pressure_level'], text=True, timeout=2).strip())
    free = subprocess.check_output(['memory_pressure', '-Q'], text=True, timeout=2)
    percent = re.search(r'free percentage:\s*(\d+)%', free)
    swap = subprocess.check_output(['sysctl', '-n', 'vm.swapusage'], text=True, timeout=2).strip()
    return {'pressureLevel': level, 'freePercent': int(percent[1]) if percent else None, 'swap': swap}


def run(command, log, report, seconds, max_rss_mib, max_footprint_mib, pressure_guard=False):
    initial_memory = system_memory() if pressure_guard else None
    if initial_memory and initial_memory['pressureLevel'] != 1:
        raise RuntimeError('System memory pressure is not normal; no worker started')
    start = time.monotonic()
    started_utc = datetime.now(timezone.utc).isoformat()
    baseline = processes()
    tracked = {}
    samples = []
    reason = None
    last_footprint = 0
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open('w') as output:
        child = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            while True:
                rows = processes()
                # Learn ancestry while parents exist; retain it after reparenting.
                changed = True
                while changed:
                    changed = False
                    for pid, row in rows.items():
                        if pid not in baseline and pid not in tracked and (
                            pid == child.pid or row['group'] == child.pid or row['parent'] == child.pid or row['parent'] in tracked
                        ):
                            tracked[pid] = row['executable']
                            changed = True
                live = {pid: row for pid, row in rows.items() if tracked.get(pid) == row['executable']}
                elapsed = time.monotonic() - start
                sample = {'seconds': round(elapsed, 3), 'rssKiB': sum(r['rssKiB'] for r in live.values()), 'pids': list(live)}
                if elapsed - last_footprint >= 3:
                    measured = {pid: physical_footprint(pid) for pid, row in live.items()
                                if row['executable'].endswith(('flutter_tester', '/MBSketch'))}
                    if pressure_guard:
                        sample['systemMemory'] = system_memory()
                    sample['physicalFootprintBytes'] = {str(pid): value for pid, value in measured.items() if value is not None}
                    last_footprint = elapsed
                samples.append(sample)
                if sample.get('systemMemory', {}).get('pressureLevel', 1) != 1:
                    reason = 'System memory-pressure safety limit'
                if sample['rssKiB'] > max_rss_mib * 1024:
                    reason = 'RSS safety limit'
                if any(value > max_footprint_mib * 1048576 for value in sample.get('physicalFootprintBytes', {}).values()):
                    reason = 'Physical-footprint safety limit'
                if elapsed >= seconds:
                    reason = 'Wall-clock safety deadline'
                if child.poll() is not None or reason:
                    break
                time.sleep(.2)
        finally:
            # This process group was created solely for this invocation.
            try:
                os.killpg(child.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            for sig in [signal.SIGTERM, signal.SIGKILL]:
                for pid, row in processes().items():
                    if pid not in baseline and tracked.get(pid) == row['executable']:
                        try:
                            os.kill(pid, sig)
                        except ProcessLookupError:
                            pass
                if sig == signal.SIGTERM:
                    time.sleep(.2)
            child.wait(timeout=2)
    remaining = [pid for pid, row in processes().items() if pid not in baseline and tracked.get(pid) == row['executable']]
    result = {'startedUTC': started_utc, 'command': command,
              'exitCode': child.returncode, 'safetyStop': reason, 'seconds': round(time.monotonic()-start, 3),
              'peakRSSKiB': max((s['rssKiB'] for s in samples), default=0),
              'remainingOwnedPids': remaining, 'samples': samples,
              'limits': {'seconds': seconds, 'rssMiB': max_rss_mib, 'physicalFootprintMiB': max_footprint_mib, 'systemPressureGuard': pressure_guard},
              'initialSystemMemory': initial_memory,
              'scope': 'CLI process ancestry only; no pre-existing processes, user data or system settings modified'}
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({k:v for k,v in result.items() if k!='samples'}, indent=2), flush=True)
    return 124 if reason else (child.returncode or (1 if remaining else 0))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--seconds', type=float, required=True)
    parser.add_argument('--max-rss-mib', type=int, required=True)
    parser.add_argument('--max-footprint-mib', type=int, required=True)
    parser.add_argument('--log', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--system-pressure-guard', action='store_true')
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1]==['--'] else args.command
    if not command or min(args.seconds, args.max_rss_mib, args.max_footprint_mib)<=0:
        parser.error('Provide a command and positive explicit safety limits.')
    raise SystemExit(run(command, args.log, args.report, args.seconds, args.max_rss_mib, args.max_footprint_mib, args.system_pressure_guard))


if __name__=='__main__':
    main()

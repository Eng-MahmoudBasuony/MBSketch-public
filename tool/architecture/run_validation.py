"""Run source-qualified Flutter checks with bounded, owned-process execution.

Each invocation preserves a unique evidence directory. Deadlines observe both
wall and monotonic time because host sleep can advance only the former. Cleanup
targets the new POSIX process group created for one check, never other sessions.
Detached GUI/native jobs require their own ownership/acceptance protocol.
"""

import argparse
import codecs
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import selectors
import signal
import stat
import subprocess
import sys
import time
import uuid


ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

# Share the release gate's qualification rule, including rejection of exit-zero
# interrupted runs and earlier embedded passing summaries.
from tool.architecture.report_checks import flutter_suite_completed


ANSI_ESCAPE = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
TEST_PROGRESS = re.compile(
    r"^\d{2,}:\d{2}(?::\d{2})? (?P<counts>\+\d+(?: [~-]\d+)*): (?P<title>.*)$"
)
DEFAULT_NO_PROGRESS_SECONDS = 600.0
DEFAULT_ANALYZE_SECONDS = 600.0
# The existing complete sequential suite includes long native/capture cases.
# Bound its overall duration separately from an individual stalled operation.
DEFAULT_SUITE_SECONDS = 10800.0


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")


def capture_source(root):
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=root)

    listed = git("ls-files", "-co", "--exclude-standard", "-z").split(b"\0")
    paths = sorted(set(listed) - {b""})
    files = {}
    for encoded_path in paths:
        name = os.fsdecode(encoded_path)
        path = root / name
        try:
            metadata = path.lstat()
        except FileNotFoundError:
            files[name] = {"missing": True}
            continue
        entry = {"mode": stat.S_IMODE(metadata.st_mode)}
        if path.is_symlink():
            entry["symlink"] = os.readlink(path)
        elif path.is_file():
            digest = hashlib.sha256()
            with path.open("rb") as source:
                for chunk in iter(lambda: source.read(1024 * 1024), b""):
                    digest.update(chunk)
            entry.update(sha256=digest.hexdigest(), bytes=metadata.st_size)
        else:
            entry["type"] = stat.S_IFMT(metadata.st_mode)
        files[name] = entry
    return {
        "head": git("rev-parse", "HEAD").decode().strip(),
        "status": git("status", "--porcelain=v1").decode().strip(),
        "files": files,
    }


def source_changes(before, after):
    return {
        "headChanged": before["head"] != after["head"],
        "statusChanged": before["status"] != after["status"],
        "files": [
            name
            for name in sorted(set(before["files"]) | set(after["files"]))
            if before["files"].get(name) != after["files"].get(name)
        ],
    }


def new_attempt(output_root):
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    attempt = output_root / f"{stamp}-{uuid.uuid4().hex[:12]}"
    attempt.mkdir(parents=True, exist_ok=False)
    return attempt


def progress_key(line, kind):
    if kind == "flutter_test":
        match = TEST_PROGRESS.fullmatch(line)
        if match is None:
            return None
        # Repainted elapsed timestamps and repeated warnings are not progress.
        return (match["counts"], match["title"])
    return line


class OutputProgress:
    def __init__(self, kind, wall, monotonic):
        self.kind = kind
        self.wall = wall
        self.monotonic = monotonic
        self.key = None
        self.last_line = ""
        self.pending = ""
        self.events = 0

    def line(self, value, wall, monotonic):
        value = ANSI_ESCAPE.sub("", value).strip()
        if not value:
            return
        self.last_line = value
        key = progress_key(value, self.kind)
        if key is not None and key != self.key:
            self.key = key
            self.wall = wall
            self.monotonic = monotonic
            self.events += 1

    def feed(self, value, wall, monotonic):
        self.pending += value.replace("\r", "\n")
        lines = self.pending.split("\n")
        self.pending = lines.pop()
        for line in lines:
            self.line(line, wall, monotonic)

    def finish(self, wall, monotonic):
        if self.pending:
            self.line(self.pending, wall, monotonic)
            self.pending = ""


def owned_group_processes(group):
    output = subprocess.check_output(["ps", "-axo", "pid=,pgid=,stat="], text=True)
    result = []
    for line in output.splitlines():
        pid, process_group, state = line.split()
        if int(process_group) == group and not state.startswith("Z"):
            result.append(int(pid))
    return result


def retire_group(process, grace_seconds):
    """Retire inherited children too when the command leader already exited."""
    for sig in (signal.SIGTERM, signal.SIGKILL):
        if not owned_group_processes(process.pid):
            break
        try:
            os.killpg(process.pid, sig)
        except ProcessLookupError:
            break
        if sig == signal.SIGTERM:
            wall_deadline = time.time() + grace_seconds
            monotonic_deadline = time.monotonic() + grace_seconds
            while owned_group_processes(process.pid):
                if time.time() >= wall_deadline or time.monotonic() >= monotonic_deadline:
                    break
                time.sleep(0.05)
    try:
        process.wait(timeout=2)
    except subprocess.TimeoutExpired:
        pass
    return owned_group_processes(process.pid)


def run_command(
    command,
    root,
    attempt,
    name,
    *,
    kind,
    total_seconds,
    no_progress_seconds,
    echo=False,
    wall_clock=None,
    poll_seconds=0.1,
    cleanup_grace_seconds=2,
):
    if os.name != "posix":
        raise ValueError("Validation requires POSIX process-group ownership.")
    if kind not in {"command", "flutter_test"}:
        raise ValueError(f"Unknown check kind: {kind}")
    limits = (total_seconds, no_progress_seconds, poll_seconds, cleanup_grace_seconds)
    if not all(math.isfinite(value) and value > 0 for value in limits):
        raise ValueError("Validation deadlines and polling intervals must be positive and finite.")
    if not command or not name or name in {".", ".."} or Path(name).name != name:
        raise ValueError("Provide a command and a plain evidence name.")
    clock = wall_clock or time.time
    started_wall = clock()
    started_monotonic = time.monotonic()
    progress = OutputProgress(kind, started_wall, started_monotonic)
    log_path = attempt / f"{name}.log"
    receipt_path = attempt / f"{name}.json"
    receipt = {
        "command": list(command),
        "cwd": str(root),
        "kind": kind,
        "startedUTC": datetime.now(timezone.utc).isoformat(),
        "totalSecondsLimit": total_seconds,
        "noProgressSecondsLimit": no_progress_seconds,
        "log": str(log_path),
        "passed": False,
        "stopReason": None,
        "exitCode": None,
        "remainingOwnedPids": [],
    }
    process = None
    decoder = codecs.getincrementaldecoder("utf-8")(errors="replace")
    selector = selectors.DefaultSelector()

    with log_path.open("xb") as log:
        def watchdog_reason():
            wall, monotonic = clock(), time.monotonic()
            if max(wall - started_wall, monotonic - started_monotonic) >= total_seconds:
                return "total_timeout"
            idle = max(wall - progress.wall, monotonic - progress.monotonic)
            return "no_progress_timeout" if idle >= no_progress_seconds else None

        def consume():
            data = os.read(process.stdout.fileno(), 65536)
            if not data:
                selector.unregister(process.stdout)
                return
            log.write(data)
            log.flush()
            text = decoder.decode(data)
            progress.feed(text, clock(), time.monotonic())
            if echo:
                print(text, end="", flush=True)

        try:
            process = subprocess.Popen(
                command,
                cwd=root,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                start_new_session=True,
            )
            receipt["pid"] = process.pid
            write_json(receipt_path, receipt)
            os.set_blocking(process.stdout.fileno(), False)
            selector.register(process.stdout, selectors.EVENT_READ)
            while True:
                reason = watchdog_reason()
                if reason:
                    receipt["stopReason"] = reason
                    break
                events = selector.select(poll_seconds)
                # Check before consuming queued output: a suspended host may
                # wake with old progress waiting in the pipe after its deadline.
                reason = watchdog_reason()
                if reason:
                    receipt["stopReason"] = reason
                    break
                for _key, _events in events:
                    consume()
                if process.poll() is not None:
                    # A child may still hold and continuously write stdout.
                    # Retire the owned group before draining its finite buffer.
                    break
        except KeyboardInterrupt:
            receipt["stopReason"] = "interrupted"
        except OSError as error:
            receipt["stopReason"] = "execution_error"
            receipt["error"] = str(error)
        finally:
            if process is not None:
                receipt["remainingOwnedPids"] = retire_group(process, cleanup_grace_seconds)
                receipt["exitCode"] = process.poll()
                drain_started = time.monotonic()
                while selector.get_map() and selector.select(0):
                    if time.monotonic() - drain_started >= cleanup_grace_seconds:
                        receipt['stopReason'] = receipt['stopReason'] or 'output_drain_timeout'
                        break
                    consume()
                process.stdout.close()
            selector.close()
            progress.feed(decoder.decode(b"", final=True), clock(), time.monotonic())
            progress.finish(clock(), time.monotonic())

    receipt.update(
        finishedUTC=datetime.now(timezone.utc).isoformat(),
        wallSeconds=round(clock() - started_wall, 3),
        monotonicSeconds=round(time.monotonic() - started_monotonic, 3),
        lastNonemptyLine=progress.last_line,
        progressEvents=progress.events,
    )
    report_passed = kind != "flutter_test" or flutter_suite_completed(progress.last_line)
    receipt["completePassingReport"] = report_passed if kind == "flutter_test" else None
    receipt["passed"] = (
        receipt["stopReason"] is None
        and receipt["exitCode"] == 0
        and not receipt["remainingOwnedPids"]
        and report_passed
    )
    if receipt["stopReason"] is None and not receipt["passed"]:
        if receipt["exitCode"] != 0:
            receipt["qualificationFailure"] = "nonzero_exit"
        elif receipt["remainingOwnedPids"]:
            receipt["qualificationFailure"] = "owned_cleanup_incomplete"
        else:
            receipt["qualificationFailure"] = "incomplete_passing_report"
    write_json(receipt_path, receipt)
    return receipt


def validation_commands(flutter):
    return {
        "analyze": [str(flutter), "analyze", "--no-pub"],
        "tests": [
            str(flutter), "test", "--no-pub",
            "--dart-define=NATIVE_EXPORT_TEST=true", "--concurrency=1", "--reporter=expanded",
        ],
    }


def validate(root, output_root, flutter, checks, *, analyze_seconds, suite_seconds, no_progress_seconds):
    supported = validation_commands(flutter)
    if (not checks or len(checks) != len(set(checks))
            or any(name not in supported for name in checks)):
        raise ValueError('Request at least one supported check, without duplicates.')
    if not all(math.isfinite(value) and value > 0 for value in (
        analyze_seconds, suite_seconds, no_progress_seconds,
    )):
        raise ValueError('Validation deadlines must be positive and finite.')
    attempt = new_attempt(output_root)
    print(f"Validation evidence: {attempt}", flush=True)
    summary = {"passed": False, "requestedChecks": checks, "checks": []}
    write_json(attempt / "summary.json", summary)
    try:
        before = capture_source(root)
    except (OSError, subprocess.CalledProcessError) as error:
        summary["sourceCaptureError"] = str(error)
        write_json(attempt / "summary.json", summary)
        return summary, attempt
    write_json(attempt / "source-before.json", before)
    commands = validation_commands(flutter)
    results = []
    for name in checks:
        result = run_command(
            commands[name], root, attempt, name,
            kind="flutter_test" if name == "tests" else "command",
            total_seconds=suite_seconds if name == "tests" else analyze_seconds,
            no_progress_seconds=no_progress_seconds,
            echo=True,
        )
        results.append(result)
        if not result["passed"]:
            break
    try:
        after = capture_source(root)
    except (OSError, subprocess.CalledProcessError) as error:
        summary.update(checks=results, sourceCaptureError=str(error))
        write_json(attempt / "summary.json", summary)
        return summary, attempt
    write_json(attempt / "source-after.json", after)
    changes = source_changes(before, after)
    unchanged = not changes["headChanged"] and not changes["statusChanged"] and not changes["files"]
    summary = {
        "passed": len(results) == len(checks) and all(item["passed"] for item in results) and unchanged,
        "requestedChecks": checks,
        "checks": results,
        "sourceChanges": changes,
        "separateAcceptance": "Native/manual, listening, Profile performance and Release qualification require their separate gates.",
    }
    write_json(attempt / "summary.json", summary)
    return summary, attempt


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--flutter", default="flutter")
    parser.add_argument("--checks", nargs="+", choices=("analyze", "tests"), default=["analyze", "tests"])
    parser.add_argument("--analyze-seconds", type=float, default=DEFAULT_ANALYZE_SECONDS)
    parser.add_argument("--suite-seconds", type=float, default=DEFAULT_SUITE_SECONDS)
    parser.add_argument("--no-progress-seconds", type=float, default=DEFAULT_NO_PROGRESS_SECONDS)
    args = parser.parse_args()
    if os.name != "posix":
        parser.error("Validation requires POSIX process-group ownership.")
    if len(args.checks) != len(set(args.checks)):
        parser.error("Each check can be requested once per attempt.")
    if not all(math.isfinite(value) and value > 0 for value in (
        args.analyze_seconds, args.suite_seconds, args.no_progress_seconds,
    )):
        parser.error("Validation deadlines must be positive and finite.")
    root = args.root.resolve()
    output = (args.output or root / "artifacts/architecture-validation").resolve()
    summary, attempt = validate(
        root, output, args.flutter, args.checks,
        analyze_seconds=args.analyze_seconds,
        suite_seconds=args.suite_seconds,
        no_progress_seconds=args.no_progress_seconds,
    )
    print(f"Validation {'passed' if summary['passed'] else 'failed'}: {attempt / 'summary.json'}", flush=True)
    return 0 if summary["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())

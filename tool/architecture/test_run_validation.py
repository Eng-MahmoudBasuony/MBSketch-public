"""Real subprocess regressions for validation evidence and owned cleanup."""

import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from tool.architecture import run_validation as validation


@unittest.skipUnless(os.name == "posix", "Runner uses POSIX process-group ownership")
class ValidationCommandTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="validation-runner-test-")
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.attempt = validation.new_attempt(self.root / "evidence")

    def run_code(self, code, **options):
        limits = {
            "kind": "flutter_test",
            "total_seconds": 3,
            "no_progress_seconds": 2,
            "poll_seconds": 0.02,
            "cleanup_grace_seconds": 0.15,
        }
        limits.update(options)
        return validation.run_command(
            [sys.executable, "-u", "-c", code],
            self.root,
            self.attempt,
            "check",
            **limits,
        )

    def test_complete_report_with_skips_preserves_raw_log_and_receipt(self):
        result = self.run_code("print('00:01 +32 ~2: All tests passed!')")
        self.assertTrue(result["passed"])
        self.assertTrue(result["completePassingReport"])
        self.assertEqual(result["remainingOwnedPids"], [])
        self.assertEqual(json.loads((self.attempt / "check.json").read_text()), result)
        self.assertIn("+32 ~2", (self.attempt / "check.log").read_text())

    def test_exit_zero_incomplete_report_is_rejected(self):
        result = self.run_code("print('00:01 +32: waiting on existing operation')")
        self.assertEqual(result["exitCode"], 0)
        self.assertFalse(result["passed"])
        self.assertFalse(result["completePassingReport"])

    def test_earlier_passing_report_does_not_hide_interrupted_final_report(self):
        result = self.run_code(
            "print('00:01 +2: All tests passed!');"
            "print('00:02 +32 ~2 -1: loading fixture [E]')"
        )
        self.assertFalse(result["passed"])
        self.assertFalse(result["completePassingReport"])

    def test_nonzero_exit_rejected_even_with_complete_report(self):
        result = self.run_code("print('00:01 +32: All tests passed!');raise SystemExit(7)")
        self.assertEqual(result["exitCode"], 7)
        self.assertTrue(result["completePassingReport"])
        self.assertFalse(result["passed"])

    def test_ansi_partial_final_line_is_qualified_by_release_predicate(self):
        result = self.run_code("print('\\x1b[32m00:01 +32: All tests passed!\\x1b[0m', end='')")
        self.assertTrue(result["passed"])
        self.assertEqual(result["lastNonemptyLine"], "00:01 +32: All tests passed!")

    def test_total_timeout_retires_only_owned_group_and_children(self):
        other = subprocess.Popen([sys.executable, "-c", "import time;time.sleep(20)"])
        try:
            result = self.run_code(
                "import subprocess,sys,time;"
                "child=subprocess.Popen([sys.executable,'-c','import time;time.sleep(20)']);"
                "print('owned-child',child.pid);time.sleep(20)",
                total_seconds=0.3,
            )
            self.assertEqual(result["stopReason"], "total_timeout")
            self.assertFalse(result["passed"])
            self.assertEqual(result["remainingOwnedPids"], [])
            self.assertIsNone(other.poll())
        finally:
            other.terminate()
            other.wait(timeout=2)

    def test_exited_leader_cannot_leave_an_inherited_stdout_flood_unbounded(self):
        flood = "import os\nwhile True: os.write(1, b'caught child warning\\n' * 128)"
        started = time.monotonic()
        result = self.run_code(
            "import subprocess,sys,time;"
            "print('00:01 +32: All tests passed!');"
            f"subprocess.Popen([sys.executable, '-u', '-c', {flood!r}]);"
            "time.sleep(.08)",
            total_seconds=.8, no_progress_seconds=.7,
        )
        self.assertLess(time.monotonic() - started, 2)
        self.assertEqual(result['exitCode'], 0)
        self.assertEqual(result['remainingOwnedPids'], [])
        self.assertFalse(result['completePassingReport'])
        self.assertFalse(result['passed'])
        self.assertIn('caught child warning', (self.attempt / 'check.log').read_text())

    def test_warning_output_does_not_reset_reporter_progress_watchdog(self):
        result = self.run_code(
            "import time\nprint('00:00 +0: waiting')\n"
            "while True:\n print('caught warning remains active');time.sleep(.02)",
            no_progress_seconds=0.25,
        )
        self.assertEqual(result["stopReason"], "no_progress_timeout")
        self.assertGreater((self.attempt / "check.log").stat().st_size, 50)
        self.assertFalse(result["passed"])

    def test_elapsed_timestamp_redraw_is_not_new_test_progress(self):
        result = self.run_code(
            "import time\nn=0\nwhile True:\n"
            " print(f'00:{n:02d} +0: waiting');n+=1;time.sleep(.02)",
            no_progress_seconds=0.25,
        )
        self.assertEqual(result["stopReason"], "no_progress_timeout")
        self.assertEqual(result["progressEvents"], 1)

    def test_real_test_advancement_resets_no_progress_deadline(self):
        result = self.run_code(
            "import time\nfor n in range(6):\n"
            " print(f'00:00 +{n}: case{n}');time.sleep(.05)\n"
            "print('00:01 +6: All tests passed!')",
            no_progress_seconds=0.2,
        )
        self.assertTrue(result["passed"])
        self.assertEqual(result["progressEvents"], 7)

    def test_active_progress_cannot_extend_total_deadline(self):
        result = self.run_code(
            "import time\nn=0\nwhile True:\n"
            " print(f'00:00 +{n}: case{n}');n+=1;time.sleep(.02)",
            total_seconds=0.3,
            no_progress_seconds=1,
        )
        self.assertEqual(result["stopReason"], "total_timeout")
        self.assertGreater(result["progressEvents"], 1)

    def test_wall_clock_jump_triggers_deadline_without_monotonic_delay(self):
        started = time.monotonic()
        initial_wall = time.time()

        def wall():
            elapsed = time.monotonic() - started
            return initial_wall + elapsed + (1000 if elapsed > 0.1 else 0)

        result = self.run_code("import time;time.sleep(20)", wall_clock=wall)
        self.assertEqual(result["stopReason"], "total_timeout")
        self.assertLess(result["monotonicSeconds"], 2)
        self.assertGreater(result["wallSeconds"], 1000)
        self.assertEqual(result["remainingOwnedPids"], [])

    def test_spawn_error_preserves_failed_receipt(self):
        result = validation.run_command(
            [str(self.root / "missing-command")], self.root, self.attempt, "check",
            kind="command", total_seconds=3, no_progress_seconds=2,
        )
        self.assertEqual(result["stopReason"], "execution_error")
        self.assertFalse(result["passed"])
        self.assertIn("error", json.loads((self.attempt / "check.json").read_text()))

    def test_existing_log_is_never_overwritten(self):
        log = self.attempt / "check.log"
        log.write_text("previous evidence")
        with self.assertRaises(FileExistsError):
            self.run_code("print('00:01 +1: All tests passed!')")
        self.assertEqual(log.read_text(), "previous evidence")

    def test_invalid_watchdog_limits_cannot_start_unbounded_process(self):
        for invalid in (0, -1, float("nan"), float("inf")):
            with self.subTest(limit=invalid), patch.object(validation.subprocess, "Popen") as start:
                with self.assertRaises(ValueError):
                    self.run_code("print('must not start')", total_seconds=invalid)
                start.assert_not_called()

    def test_new_attempts_preserve_previous_evidence(self):
        (self.attempt / "retained.log").write_text("previous evidence")
        following = validation.new_attempt(self.root / "evidence")
        self.assertNotEqual(following, self.attempt)
        self.assertEqual((self.attempt / "retained.log").read_text(), "previous evidence")

    def test_release_command_keeps_native_define_and_sequential_policy(self):
        commands = validation.validation_commands("selected-flutter")
        self.assertEqual(commands["analyze"], ["selected-flutter", "analyze", "--no-pub"])
        self.assertIn("--dart-define=NATIVE_EXPORT_TEST=true", commands["tests"])
        self.assertIn("--concurrency=1", commands["tests"])
        self.assertIn("--reporter=expanded", commands["tests"])
        self.assertIn("--no-pub", commands["tests"])


class SourceQualificationTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory(prefix="validation-source-test-")
        self.addCleanup(self.directory.cleanup)
        self.folder = Path(self.directory.name)
        self.root = self.folder / "repo"
        self.root.mkdir()
        subprocess.run(["git", "init", "-q"], cwd=self.root, check=True)
        self.document = self.root / "document.txt"
        self.document.write_text("original")
        subprocess.run(["git", "add", "document.txt"], cwd=self.root, check=True)
        subprocess.run(
            ["git", "-c", "user.name=Validation test", "-c", "user.email=test@example.invalid",
             "commit", "-qm", "fixture"], cwd=self.root, check=True,
        )

    def test_invalid_requests_cannot_create_attempts_or_start_checks(self):
        for checks in ([], ['tests', 'tests'], ['unrecognized']):
            with self.subTest(checks=checks), patch.object(validation, 'new_attempt') as attempt, \
                    patch.object(validation, 'run_command') as start:
                with self.assertRaisesRegex(ValueError, 'supported check'):
                    validation.validate(
                        self.root, self.folder / 'evidence', 'flutter', checks,
                        analyze_seconds=3, suite_seconds=3, no_progress_seconds=2,
                    )
                attempt.assert_not_called()
                start.assert_not_called()
        self.assertFalse((self.folder / 'evidence').exists())

    def test_capture_preserves_dirty_untracked_deleted_and_symlink_identity(self):
        self.document.write_text("existing owner edit")
        (self.root / "untracked.txt").write_text("existing untracked source")
        (self.root / "linked.txt").symlink_to("document.txt")
        before = validation.capture_source(self.root)
        self.assertIn("untracked.txt", before["files"])
        self.assertEqual(before["files"]["linked.txt"]["symlink"], "document.txt")
        after = validation.capture_source(self.root)
        self.assertEqual(validation.source_changes(before, after)["files"], [])
        self.document.unlink()
        changed = validation.capture_source(self.root)
        self.assertEqual(changed["files"]["document.txt"], {"missing": True})
        self.assertIn("document.txt", validation.source_changes(before, changed)["files"])

    def test_source_mutation_rejects_otherwise_successful_validation(self):
        flutter = self.folder / "fake_flutter"
        flutter.write_text(
            f"#!{sys.executable}\nfrom pathlib import Path\n"
            "Path('document.txt').write_text('unexpected mutation')\nprint('No issues found!')\n"
        )
        flutter.chmod(0o755)
        with contextlib.redirect_stdout(io.StringIO()):
            summary, attempt = validation.validate(
                self.root, self.folder / "evidence", flutter, ["analyze"],
                analyze_seconds=3, suite_seconds=3, no_progress_seconds=2,
            )
        self.assertTrue(summary["checks"][0]["passed"])
        self.assertFalse(summary["passed"])
        self.assertIn("document.txt", summary["sourceChanges"]["files"])
        self.assertTrue((attempt / "source-before.json").is_file())
        self.assertTrue((attempt / "source-after.json").is_file())

    def test_source_capture_failure_prevents_checks_and_preserves_failed_attempt(self):
        with patch.object(validation, "capture_source", side_effect=OSError("cannot read source")), \
                patch.object(validation, "run_command") as start, \
                contextlib.redirect_stdout(io.StringIO()):
            summary, attempt = validation.validate(
                self.root, self.folder / "evidence", "flutter", ["analyze"],
                analyze_seconds=3, suite_seconds=3, no_progress_seconds=2,
            )
        start.assert_not_called()
        self.assertFalse(summary["passed"])
        self.assertIn("cannot read source", summary["sourceCaptureError"])
        self.assertEqual(json.loads((attempt / "summary.json").read_text()), summary)


if __name__ == "__main__":
    unittest.main()

"""Interrupted test execution must never qualify a release archive."""
import importlib.util
import io
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    'prepare_release', Path(__file__).parents[1] / 'prepare_release.py')
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class ReleasePreparationTests(unittest.TestCase):
    def test_complete_report_with_existing_skips_qualifies(self):
        for line in ['40:00 +2030 ~9: All tests passed!',
                     '01:02:03 +2030: All tests passed!']:
            with self.subTest(line=line):
                self.assertTrue(release.flutter_suite_completed(line))

    def test_partial_failed_and_embedded_reports_do_not_qualify(self):
        for line in ['', '15:40 +989 ~7 -1: loading fixture [E]',
                     '00:00 +0: All tests passed!',
                     '00:00 +1 -1: All tests passed!',
                     '00:00 +1: fixture printing All tests passed!']:
            with self.subTest(line=line):
                self.assertFalse(release.flutter_suite_completed(line))

    def validation(self, *, passed=True, line='00:01 +2030 ~9: All tests passed!', code=0):
        return ({'passed': passed, 'checks': [{
            'passed': passed, 'lastNonemptyLine': line, 'exitCode': code,
            'command': ['flutter', 'test'],
        }]}, Path('/ignored/validation/attempt'))

    def test_interrupted_zero_exit_rejected_even_after_earlier_summary(self):
        with patch.object(release, 'validate', return_value=self.validation(
                passed=False, line='15:40 +989 ~7 -1: loading fixture [E]')):
            with self.assertRaises(SystemExit):
                release.run_flutter_tests()

    def test_nonzero_exit_rejected_even_with_complete_report(self):
        with patch.object(release, 'validate', return_value=self.validation(passed=False, code=1)):
            with self.assertRaises(release.subprocess.CalledProcessError):
                release.run_flutter_tests()

    def test_complete_success_delegates_to_bounded_source_qualified_suite(self):
        with patch.object(release, 'validate', return_value=self.validation()) as start:
            release.run_flutter_tests()
        self.assertEqual(start.call_args.args, (
            release.ROOT, release.ROOT / 'artifacts/architecture-validation/release',
            'flutter', ['tests'],
        ))
        self.assertEqual(start.call_args.kwargs['suite_seconds'], release.DEFAULT_SUITE_SECONDS)
        self.assertEqual(start.call_args.kwargs['no_progress_seconds'], release.DEFAULT_NO_PROGRESS_SECONDS)

    def test_source_drift_and_missing_result_are_rejected(self):
        for summary in [self.validation(passed=False)[0], {'passed': True, 'checks': []},
                        {'passed': False, 'sourceCaptureError': 'missing repository'}]:
            with self.subTest(summary=summary):
                with patch.object(release, 'validate', return_value=(summary, Path('/evidence'))):
                    with self.assertRaises(SystemExit):
                        release.run_flutter_tests()

    def test_defensive_final_report_check_remains_mandatory(self):
        with patch.object(release, 'validate', return_value=self.validation(line='partial')):
            with self.assertRaises(SystemExit):
                release.run_flutter_tests()


if __name__ == '__main__':
    unittest.main()

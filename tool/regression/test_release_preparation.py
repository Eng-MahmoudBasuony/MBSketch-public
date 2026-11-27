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


class Process:
    def __init__(self, text, code=0):
        self.stdout = io.StringIO(text)
        self.code = code

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.stdout.close()

    def wait(self):
        return self.code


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

    def test_interrupted_zero_exit_rejected_even_after_earlier_summary(self):
        text = ('00:00 +3: All tests passed!\n'
                '15:40 +989 ~7 -1: loading fixture [E]\n')
        with patch.object(release.subprocess, 'Popen', return_value=Process(text)):
            with patch('sys.stdout', new=io.StringIO()):
                with self.assertRaises(SystemExit):
                    release.run_flutter_tests()

    def test_nonzero_exit_rejected_even_with_complete_report(self):
        with patch.object(release.subprocess, 'Popen', return_value=Process(
                '00:01 +3: All tests passed!\n', code=1)):
            with patch('sys.stdout', new=io.StringIO()):
                with self.assertRaises(release.subprocess.CalledProcessError):
                    release.run_flutter_tests()

    def test_complete_success_is_accepted_and_native_tests_are_enabled(self):
        with patch.object(release.subprocess, 'Popen', return_value=Process(
                '00:01 +2030 ~9: All tests passed!\n')) as start:
            with patch('sys.stdout', new=io.StringIO()):
                release.run_flutter_tests()
        args = start.call_args.args[0]
        self.assertIn('--dart-define=NATIVE_EXPORT_TEST=true', args)
        self.assertIn('--concurrency=1', args)
        self.assertIn('--reporter=expanded', args)


if __name__ == '__main__':
    unittest.main()

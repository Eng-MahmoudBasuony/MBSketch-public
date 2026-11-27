"""Protect prior reports and scoped runner cleanup when a history audit fails."""
import importlib.util
import pathlib
import subprocess
import tempfile
import types
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    'history_audit', pathlib.Path(__file__).with_name('run_history_audit.py'))
history = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(history)


class HistoryAuditSafetyTest(unittest.TestCase):
    def test_existing_report_is_preserved_without_launching_a_process(self):
        with tempfile.TemporaryDirectory() as folder:
            report = pathlib.Path(folder) / 'report.json'
            report.write_bytes(b'previous report')
            with mock.patch('sys.argv', ['audit', '--output', str(report)]), \
                    mock.patch.object(history.subprocess, 'run') as run:
                with self.assertRaisesRegex(SystemExit, 'already exists'):
                    history.main()
            self.assertEqual(report.read_bytes(), b'previous report')
            run.assert_not_called()

    def run_failed_audit(self, fail_on_prepare, lifecycle=False):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            runner = root / 'runner'
            (runner / 'integration_test').mkdir(parents=True)
            (runner / 'test_driver').mkdir()
            template = root / ('gesture_lifecycle.dart.template' if lifecycle else 'undo_history.dart.template')
            template.write_text('synthetic fixture only')
            report = root / 'output with $' / 'report.json'
            audit = types.SimpleNamespace(
                RUNNER=runner, owned_processes=mock.Mock(return_value={111}),
                retire=mock.Mock())
            loader = types.SimpleNamespace(exec_module=lambda module: None)
            spec = types.SimpleNamespace(loader=loader)
            failure = subprocess.CalledProcessError(1, ['flutter', 'drive'])
            effects = [failure] if fail_on_prepare else [None, failure]
            with mock.patch('sys.argv', ['audit', '--output', str(report), *(['--lifecycle'] if lifecycle else [])]), \
                    mock.patch.object(history, 'ROOT', root), \
                    mock.patch.object(history, 'HERE', root / 'run_history_audit.py'), \
                    mock.patch.object(history.importlib.util, 'spec_from_file_location', return_value=spec), \
                    mock.patch.object(history.importlib.util, 'module_from_spec', return_value=audit), \
                    mock.patch.object(history.subprocess, 'run', side_effect=effects):
                with self.assertRaises(subprocess.CalledProcessError):
                    history.main()
            audit.retire.assert_called_once_with({111})
            self.assertFalse(report.exists())
            self.assertEqual(template.read_text(), 'synthetic fixture only')
            if not fail_on_prepare:
                driver = (runner / 'test_driver/history_driver.dart').read_text()
                self.assertIn('%24', driver)
                self.assertNotIn('output with $', driver)

    def test_lifecycle_fixture_selection_preserves_owned_process_cleanup(self):
        self.run_failed_audit(fail_on_prepare=False, lifecycle=True)

    def test_failed_preparation_still_retires_only_owned_runner_processes(self):
        self.run_failed_audit(fail_on_prepare=True)

    def test_failed_drive_preserves_fixture_and_retires_only_owned_processes(self):
        self.run_failed_audit(fail_on_prepare=False)


if __name__ == '__main__':
    unittest.main()

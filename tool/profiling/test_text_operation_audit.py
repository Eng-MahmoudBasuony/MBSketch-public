"""Protect prior reports and scoped runner cleanup when a text operation audit fails."""
import importlib.util
import pathlib
import subprocess
import tempfile
import types
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    'text_operation_audit', pathlib.Path(__file__).with_name('run_text_operation_audit.py'))
text_operation = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(text_operation)


class TextOperationAuditSafetyTest(unittest.TestCase):
    def test_existing_report_is_preserved_without_launching_a_process(self):
        with tempfile.TemporaryDirectory() as folder:
            report = pathlib.Path(folder) / 'report.json'
            report.write_bytes(b'previous report')
            with mock.patch('sys.argv', ['audit', '--output', str(report)]), \
                    mock.patch.object(text_operation.subprocess, 'run') as run:
                with self.assertRaisesRegex(SystemExit, 'already exists'):
                    text_operation.main()
            self.assertEqual(report.read_bytes(), b'previous report')
            run.assert_not_called()

    def run_failed_audit(self, fail_on_prepare, comparison=False):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            runner = root / 'runner'
            (runner / 'integration_test').mkdir(parents=True)
            (runner / 'test_driver').mkdir()
            template = root / ('text_target.dart.template' if comparison else 'text_operation.dart.template')
            template.write_text('synthetic fixture only')
            report = root / 'output with $' / 'report.json'
            audit = types.SimpleNamespace(
                RUNNER=runner, owned_processes=mock.Mock(return_value={111}),
                retire=mock.Mock())
            loader = types.SimpleNamespace(exec_module=lambda module: None)
            spec = types.SimpleNamespace(loader=loader)
            failure = subprocess.CalledProcessError(1, ['flutter', 'drive'])
            effects = [failure] if fail_on_prepare else [None, failure]
            with mock.patch('sys.argv', ['audit', '--output', str(report), *(['--comparison'] if comparison else [])]), \
                    mock.patch.object(text_operation, 'ROOT', root), \
                    mock.patch.object(text_operation, 'HERE', root / 'run_text_operation_audit.py'), \
                    mock.patch.object(text_operation.importlib.util, 'spec_from_file_location', return_value=spec), \
                    mock.patch.object(text_operation.importlib.util, 'module_from_spec', return_value=audit), \
                    mock.patch.object(text_operation.subprocess, 'run', side_effect=effects):
                with self.assertRaises(subprocess.CalledProcessError):
                    text_operation.main()
            audit.retire.assert_called_once_with({111})
            self.assertFalse(report.exists())
            self.assertEqual(template.read_text(), 'synthetic fixture only')
            if not fail_on_prepare:
                driver = (runner / 'test_driver/text_operation_driver.dart').read_text()
                self.assertIn('%24', driver)
                self.assertNotIn('output with $', driver)

    def test_comparison_fixture_selection_and_owned_process_cleanup(self):
        self.run_failed_audit(fail_on_prepare=False, comparison=True)

    def test_failed_preparation_still_retires_only_owned_runner_processes(self):
        self.run_failed_audit(fail_on_prepare=True)

    def test_failed_drive_preserves_fixture_and_retires_only_owned_processes(self):
        self.run_failed_audit(fail_on_prepare=False)


if __name__ == '__main__':
    unittest.main()

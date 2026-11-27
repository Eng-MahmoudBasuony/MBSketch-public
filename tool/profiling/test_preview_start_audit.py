"""Preserve audit reports and use the existing owned-process cleanup boundary."""
import importlib.util
import pathlib
import subprocess
import tempfile
import types
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    'preview_audit', pathlib.Path(__file__).with_name('run_preview_start_audit.py'))
preview = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(preview)


class PreviewAuditSafetyTest(unittest.TestCase):
    def test_existing_report_is_preserved_without_starting_runner(self):
        with tempfile.TemporaryDirectory() as folder:
            report = pathlib.Path(folder) / 'before.json'
            report.write_text('original')
            with mock.patch('sys.argv', ['audit', '--output', str(report), '--checkout', '/qa-checkout']), \
                    mock.patch.object(preview.subprocess, 'run') as run:
                with self.assertRaisesRegex(SystemExit, 'already exists'):
                    preview.main()
            run.assert_not_called()
            self.assertEqual(report.read_text(), 'original')

    def test_failed_drive_retires_only_owned_runner_and_preserves_template(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder)
            runner = root / 'runner'
            (runner / 'integration_test').mkdir(parents=True)
            (runner / 'test_driver').mkdir()
            template = root / 'preview_start.dart.template'
            template.write_text('fixture')
            (runner / 'pubspec.yaml').write_text(f'    path: {root}\n')
            report = root / 'output with $' / 'report.json'
            audit = types.SimpleNamespace(RUNNER=runner,
                owned_processes=mock.Mock(return_value={111}), retire=mock.Mock())
            spec = types.SimpleNamespace(loader=types.SimpleNamespace(exec_module=lambda _: None))
            with mock.patch('sys.argv', ['audit', '--output', str(report), '--checkout', '/qa-checkout']), \
                    mock.patch.object(preview.preview_cleanup_observer, 'install'), \
                    mock.patch.object(preview, 'ROOT', root), \
                    mock.patch.object(preview, 'HERE', root / 'run_preview_start_audit.py'), \
                    mock.patch.object(preview.importlib.util, 'spec_from_file_location', return_value=spec), \
                    mock.patch.object(preview.importlib.util, 'module_from_spec', return_value=audit), \
                    mock.patch.object(preview.subprocess, 'run', side_effect=[None, None, subprocess.CalledProcessError(1, ['flutter'])]):
                with self.assertRaises(subprocess.CalledProcessError):
                    preview.main()
            audit.retire.assert_called_once_with({111})
            self.assertFalse(report.exists())
            self.assertEqual(template.read_text(), 'fixture')
            driver = (runner / 'test_driver/preview_start_driver.dart').read_text()
            self.assertIn('%24', driver)
            self.assertEqual((runner / 'integration_test/preview_start_test.dart').read_text(), 'fixture')


if __name__ == '__main__':
    unittest.main()

"""Safety guards for native diagnostic runner and dependency restoration."""
import pathlib
import subprocess
import tempfile
import types
import unittest
from unittest import mock
import run_artwork_retention_audit as runner

class RunnerSafetyTests(unittest.TestCase):
    def test_existing_report_preserved(self):
        with tempfile.TemporaryDirectory() as folder:
            output = pathlib.Path(folder) / 'original.json'; output.write_text('original')
            with mock.patch('sys.argv', ['audit', '--output', str(output), '--checkout', '/qa']), mock.patch.object(runner.subprocess, 'run') as run:
                with self.assertRaises(SystemExit): runner.main()
            run.assert_not_called(); self.assertEqual(output.read_text(), 'original')

    def test_production_checkout_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            with mock.patch('sys.argv', ['audit', '--output', str(pathlib.Path(folder) / 'report.json'), '--checkout', str(runner.ROOT)]), mock.patch.object(runner.subprocess, 'run') as run:
                with self.assertRaises(SystemExit): runner.main()
            run.assert_not_called()

    def test_failed_drive_restores_dependency_and_retires_owned_processes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder); native = root / 'runner'
            (native / 'integration_test').mkdir(parents=True); (native / 'test_driver').mkdir()
            (root / 'tool/profiling').mkdir(parents=True)
            (root / 'tool/profiling/artwork_retention.dart.template').write_text('fixture')
            original = f'    path: {root}\n'; (native / 'pubspec.yaml').write_text(original)
            audit = types.SimpleNamespace(RUNNER=native, owned_processes=mock.Mock(return_value={111}), retire=mock.Mock())
            spec = types.SimpleNamespace(loader=types.SimpleNamespace(exec_module=lambda _: None))
            calls = [None, None, subprocess.CalledProcessError(1, ['flutter']), None]
            with mock.patch('sys.argv', ['audit', '--output', str(root / 'out $ report.json'), '--checkout', '/qa']), mock.patch.object(runner, 'ROOT', root), mock.patch.object(runner.importlib.util, 'spec_from_file_location', return_value=spec), mock.patch.object(runner.importlib.util, 'module_from_spec', return_value=audit), mock.patch.object(runner.subprocess, 'run', side_effect=calls):
                with self.assertRaises(subprocess.CalledProcessError): runner.main()
            audit.retire.assert_called_once_with({111})
            self.assertEqual((native / 'pubspec.yaml').read_text(), original)
            self.assertIn('%24', (native / 'test_driver/artwork_retention_driver.dart').read_text())

if __name__ == '__main__': unittest.main()

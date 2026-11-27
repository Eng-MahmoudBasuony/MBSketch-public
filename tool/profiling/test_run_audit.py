import signal
import pathlib
import tempfile
import subprocess
import unittest
from unittest.mock import call, patch
import run_audit as audit


class AuditOwnershipTest(unittest.TestCase):
    def test_only_exact_isolated_executable_matches(self):
        rows = f'101 {audit.EXECUTABLE}\n102 /Applications/MBSketch.app/Contents/MacOS/MBSketch\n103 {audit.EXECUTABLE}-other\n'
        with patch.object(audit.subprocess, 'check_output', return_value=rows):
            self.assertEqual(audit.owned_processes(), {101})

    def test_preexisting_runner_is_preserved_and_term_fallback_is_bounded(self):
        with patch.object(audit, 'owned_processes', side_effect=[{101, 202}, {101, 202}, {101, 202}]), \
             patch.object(audit.time, 'monotonic', side_effect=[0, 3]), \
             patch.object(audit.os, 'kill') as kill:
            audit.retire({101})
        self.assertEqual(kill.call_args_list, [call(202, signal.SIGTERM), call(202, signal.SIGKILL)])

    def test_already_retired_process_is_not_force_killed(self):
        with patch.object(audit, 'owned_processes', side_effect=[{101, 202}, {101}, {101}]), \
             patch.object(audit.os, 'kill') as kill:
            audit.retire({101})
        kill.assert_called_once_with(202, signal.SIGTERM)

    def test_failure_still_runs_owned_cleanup(self):
        with patch('sys.argv', ['run_audit.py', '--timeline']), \
             patch.object(audit, 'owned_processes', return_value={101}), \
             patch.object(audit.subprocess, 'run', side_effect=subprocess.CalledProcessError(1, 'prepare')), \
             patch.object(audit, 'retire') as retire:
            with self.assertRaises(subprocess.CalledProcessError):
                audit.main()
        retire.assert_called_once_with({101})

    def check_project_staging(self, fail):
        with tempfile.TemporaryDirectory() as folder:
            root = pathlib.Path(folder) / 'workspace'
            runner = root / 'artifacts/profiling/runner'
            runner.mkdir(parents=True)
            original_spec = 'flutter:\n  assets:\n    - assets/existing/\n'
            (runner / 'pubspec.yaml').write_text(original_spec)
            source = pathlib.Path(folder) / 'approved.mbsketch'
            source.write_bytes(b'approved source bytes')
            staged = []
            def run(command, **kwargs):
                if command[0] != 'flutter':
                    return
                path = runner / next(a.split('=', 2)[2] for a in command if a.startswith('--dart-define=MBSKETCH_AUDIT_ASSET='))
                bundled = runner / 'build/flutter_assets' / path.parent.name
                bundled.mkdir(parents=True)
                (bundled / path.name).write_bytes(path.read_bytes())
                self.assertNotEqual(path, source)
                self.assertEqual(path.read_bytes(), source.read_bytes())
                staged.append(path)
                if fail:
                    raise subprocess.CalledProcessError(1, command)
            with patch('sys.argv', ['run_audit.py', '--timeline', '--project', str(source)]), \
                 patch.object(audit, 'ROOT', root), \
                 patch.object(audit, 'RUNNER', runner), \
                 patch.object(audit, 'owned_processes', return_value=set()), \
                 patch.object(audit.subprocess, 'run', side_effect=run), \
                 patch.object(audit, 'retire'):
                if fail:
                    with self.assertRaises(subprocess.CalledProcessError):
                        audit.main()
                else:
                    audit.main()
            self.assertEqual(source.read_bytes(), b'approved source bytes')
            self.assertEqual(len(staged), 1)
            self.assertFalse(staged[0].parent.exists())
            self.assertFalse((runner / 'build/flutter_assets' / staged[0].parent.name).exists())
            self.assertEqual((runner / 'pubspec.yaml').read_text(), original_spec)

    def test_project_fixture_is_staged_without_mutating_source(self):
        self.check_project_staging(False)

    def test_project_fixture_is_cleaned_on_drive_failure(self):
        self.check_project_staging(True)


if __name__ == '__main__':
    unittest.main()

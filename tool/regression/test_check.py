import copy
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('regression_check', Path(__file__).with_name('check.py'))
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


class RegressionGateTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'test').mkdir()
        (self.root / 'test/preservation_test.dart').write_text('fixture')
        self.catalog = self.root / 'contracts.json'
        self.contract = {'id': 'preservation', 'behavior': 'Preserve timing',
                         'tests': ['test/preservation_test.dart'], 'fixtures': [],
                         'nativeTests': [], 'manualChecks': ['Review playback']}

    def write(self, items=None):
        self.catalog.write_text(json.dumps({'schemaVersion': 1,
                                           'contracts': items or [self.contract]}))

    def load(self):
        return check.load_contracts(self.root, self.catalog)

    def test_registered_test_removed_is_rejected(self):
        self.write()
        self.assertEqual(len(self.load()), 1)
        (self.root / 'test/preservation_test.dart').unlink()
        with self.assertRaisesRegex(ValueError, 'missing'):
            self.load()

    def test_removed_fixture_is_rejected(self):
        self.contract['fixtures'] = ['approved.png']
        self.write()
        with self.assertRaisesRegex(ValueError, 'missing'):
            self.load()

    def test_duplicate_contract_and_unknown_selection_are_rejected(self):
        self.write([self.contract, copy.deepcopy(self.contract)])
        with self.assertRaisesRegex(ValueError, 'duplicate'):
            self.load()
        with self.assertRaisesRegex(ValueError, 'Unknown'):
            check.select_contracts([self.contract], ['not-registered'])

    def test_unsafe_paths_and_empty_test_contract_are_rejected(self):
        for path in ['../elsewhere_test.dart', '/tmp/elsewhere_test.dart']:
            self.contract['tests'] = [path]
            self.write()
            with self.assertRaisesRegex(ValueError, 'unsafe'):
                self.load()
        self.contract['tests'] = []
        self.write()
        with self.assertRaisesRegex(ValueError, 'required'):
            self.load()

    def test_shared_checks_run_once_with_existing_native_export_flag(self):
        command = check.flutter_command([self.contract, self.contract])
        self.assertEqual(command.count('test/preservation_test.dart'), 1)
        self.assertIn('--dart-define=NATIVE_EXPORT_TEST=true', command)
        self.assertIn('--concurrency=1', command)

    def test_failed_flutter_process_is_not_hidden(self):
        import subprocess
        self.write()
        with patch.object(check, 'load_contracts', return_value=[self.contract]), \
                patch('sys.argv', ['check.py', '--run']), \
                patch.object(check.subprocess, 'run', side_effect=subprocess.CalledProcessError(1, ['flutter'])):
            with self.assertRaises(subprocess.CalledProcessError):
                check.main()

    def test_release_preparation_calls_gate_before_flutter_suite(self):
        source = (check.ROOT / 'tool/prepare_release.py').read_text()
        self.assertLess(source.index("run('python3', 'tool/regression/check.py')"),
                        source.index('run_flutter_tests()', source.index('def main():')))

    def test_release_verifies_embedded_bundle_before_packaging(self):
        source = (check.ROOT / 'tool/prepare_release.py').read_text()
        verify = source.index("run('codesign', '--verify', '--deep', '--strict'")
        finalize = source.index('signing = finalize_bundle(app)')
        self.assertLess(verify, source.index('def main()'))
        self.assertGreater(finalize, source.index("run('flutter', 'build'"))
        self.assertLess(finalize, source.index("run('ditto'"))


if __name__ == '__main__':
    unittest.main()

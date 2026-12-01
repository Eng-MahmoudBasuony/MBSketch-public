"""Impact-selection regressions, including empty-selection and failure guards."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from tool.ci import plan_quality as planner
from tool.ci import run_tests as runner


class ImpactTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.write('test/unrelated_test.dart', 'void main() {}')

    def write(self, name, text=''):
        file = self.root / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)
        return file

    def plan(self, *changed, **kwargs):
        return planner.plan_affected(self.root, list(changed), **kwargs)

    def test_transitive_exports_conditional_imports_and_parts(self):
        self.write('lib/leaf.dart')
        self.write('lib/alternate.dart')
        self.write('lib/part.dart', "part of 'middle.dart';")
        self.write('lib/middle.dart', "import 'leaf.dart' if (dart.library.io) 'alternate.dart'; part 'part.dart';")
        self.write('lib/api.dart', "export 'middle.dart';")
        self.write('test/consumer_test.dart', "import 'package:mbsketch/api.dart';")
        for changed in ('lib/leaf.dart', 'lib/alternate.dart', 'lib/part.dart'):
            with self.subTest(changed=changed):
                plan = self.plan(changed)
                self.assertEqual(plan['mode'], 'affected')
                self.assertEqual(plan['tests'], ['test/consumer_test.dart'])
                self.assertFalse(plan['buildMacos'])

    def test_shared_test_helper_selects_each_consumer_not_unrelated_tests(self):
        self.write('test/support/helper.dart')
        self.write('test/support/wrapper.dart', "export 'helper.dart';")
        for name in ('one', 'two'):
            self.write(f'test/{name}_test.dart', "import 'support/wrapper.dart';")
        self.assertEqual(self.plan('test/support/helper.dart')['tests'],
                         ['test/one_test.dart', 'test/two_test.dart'])

    def test_changed_test_is_executed_even_without_local_imports(self):
        self.write('test/new_test.dart', 'void main() {}')
        self.assertEqual(self.plan('test/new_test.dart')['tests'], ['test/new_test.dart'])

    def test_base_directives_retain_deleted_dependency_consumers(self):
        self.write('lib/middle.dart')
        self.write('test/consumer_test.dart', "import '../lib/middle.dart';")
        plan = self.plan('lib/deleted.dart', old_sources={
            'lib/middle.dart': "export 'deleted.dart';"})
        self.assertEqual(plan['tests'], ['test/consumer_test.dart'])

    def test_dependency_cycles_terminate(self):
        self.write('lib/a.dart', "export 'b.dart';")
        self.write('lib/b.dart', "export 'a.dart';")
        self.write('test/consumer_test.dart', "import '../lib/a.dart';")
        self.assertEqual(self.plan('lib/b.dart')['tests'], ['test/consumer_test.dart'])

    def test_comments_and_string_contents_do_not_create_dependencies(self):
        self.write('lib/leaf.dart')
        self.write('test/consumer_test.dart', "import '../lib/leaf.dart';")
        self.write('test/decoy_test.dart', '''// import '../lib/leaf.dart';
const example = "import '../lib/leaf.dart';";''')
        self.assertEqual(self.plan('lib/leaf.dart')['tests'], ['test/consumer_test.dart'])

    def test_registered_fixture_selects_its_contract_even_in_docs(self):
        self.write('test/fixture_test.dart')
        contracts = [{'fixtures': ['docs/examples/example.json'],
                      'tests': ['test/fixture_test.dart']}]
        self.assertEqual(self.plan('docs/examples/example.json', contracts=contracts)['tests'],
                         ['test/fixture_test.dart'])

    def test_global_unknown_and_uncovered_inputs_require_full_gate(self):
        self.write('lib/uncovered.dart')
        for name in ('pubspec.lock', 'l10n.yaml', 'assets/fonts/font.ttf',
                     'web/encoder_bridge.js', 'macos/Runner/Info.plist',
                     'test/flutter_test_config.dart', 'test/fixtures/unmapped.json',
                     'lib/uncovered.dart', 'tool/video_annotation/tracking/engine.py',
                     'unknown.config'):
            with self.subTest(name=name):
                plan = self.plan(name)
                self.assertEqual(plan['mode'], 'full')
                self.assertTrue(plan['buildMacos'])

    def test_docs_and_ci_tools_do_not_launch_flutter(self):
        plan = self.plan('README.md', 'docs/quality/tests.md',
                         '.github/workflows/public-quality.yml', 'tool/ci/plan_quality.py')
        self.assertEqual(plan['mode'], 'none')
        self.assertFalse(plan['runFlutter'])
        self.assertFalse(plan['buildMacos'])
        self.assertIsNone(runner.command(plan, self.root))

    def test_every_test_affected_becomes_explicit_full_plan(self):
        self.write('lib/shared.dart')
        self.write('test/unrelated_test.dart', "import '../lib/shared.dart';")
        plan = self.plan('lib/shared.dart')
        self.assertEqual(plan['mode'], 'full')
        self.assertEqual(plan['tests'], [])

    def test_dependency_outside_repository_is_not_silently_ignored(self):
        self.write('lib/a.dart', "import '../../outside.dart';")
        with self.assertRaises(ValueError):
            self.plan('lib/a.dart')

    def test_unsupported_uri_cannot_hide_one_of_multiple_consumers(self):
        self.write('lib/a.dart')
        self.write('test/consumer_test.dart', "import '../lib/a.dart';")
        for uri in ('../lib/%61.dart', r'../lib/\x61.dart', 'file:///external.dart'):
            with self.subTest(uri=uri):
                self.write('test/encoded_test.dart', f"import '{uri}';")
                with self.assertRaises(ValueError):
                    self.plan('lib/a.dart')

    def commit(self, message):
        subprocess.run(['git', 'add', '.'], cwd=self.root, check=True)
        env = {**os.environ, 'GIT_AUTHOR_NAME': 'Test', 'GIT_COMMITTER_NAME': 'Test',
               'GIT_AUTHOR_EMAIL': 'test@example.invalid', 'GIT_COMMITTER_EMAIL': 'test@example.invalid'}
        subprocess.run(['git', 'commit', '-qm', message], cwd=self.root, env=env, check=True)
        return planner.git(self.root, 'rev-parse', 'HEAD').decode().strip()

    def test_real_git_diff_uses_entire_pr_and_tracks_old_and_new_rename_paths(self):
        subprocess.run(['git', 'init', '-q'], cwd=self.root, check=True)
        self.write('lib/old name.dart')
        self.write('test/consumer_test.dart', "import '../lib/old name.dart';")
        self.write('tool/regression/contracts.json', json.dumps({'schemaVersion': 1, 'contracts': [{
            'id': 'consumer', 'behavior': 'consumer', 'tests': ['test/consumer_test.dart'],
            'fixtures': [], 'nativeTests': [], 'manualChecks': ['review']}]}))
        base = self.commit('base')
        (self.root / 'lib/old name.dart').rename(self.root / 'lib/new name.dart')
        self.write('test/consumer_test.dart', "import '../lib/new name.dart';")
        self.commit('rename dependency')
        self.write('README.md', 'last commit only changes docs')
        self.commit('docs')
        plan = planner.make_plan(self.root, 'affected', base)
        self.assertEqual(plan['mode'], 'affected')
        self.assertEqual(plan['tests'], ['test/consumer_test.dart'])
        self.assertIn('lib/old name.dart', plan['changedFiles'])
        self.assertIn('lib/new name.dart', plan['changedFiles'])
        missing = planner.make_plan(self.root, 'affected', 'unknown-base')
        self.assertEqual(missing['mode'], 'full')
        self.assertEqual(planner.make_plan(self.root, 'affected', None)['mode'], 'full')
        self.assertEqual(planner.make_plan(self.root, 'full', None)['mode'], 'full')

    def test_shallow_merge_checkout_contains_the_immutable_base(self):
        subprocess.run(['git', 'init', '-q'], cwd=self.root, check=True)
        self.write('lib/a.dart', 'const value = 1;')
        self.write('test/consumer_test.dart', "import '../lib/a.dart';")
        self.write('tool/regression/contracts.json', json.dumps({'schemaVersion': 1, 'contracts': [{
            'id': 'consumer', 'behavior': 'consumer', 'tests': ['test/consumer_test.dart'],
            'fixtures': [], 'nativeTests': [], 'manualChecks': ['review']}]}))
        self.commit('initial')
        subprocess.run(['git', 'branch', '-M', 'target'], cwd=self.root, check=True)
        subprocess.run(['git', 'checkout', '-qb', 'pr'], cwd=self.root, check=True)
        self.write('lib/a.dart', 'const value = 2;')
        self.commit('source change')
        subprocess.run(['git', 'checkout', '-q', 'target'], cwd=self.root, check=True)
        self.write('README.md', 'new base commit')
        base = self.commit('advance target')
        subprocess.run(['git', '-c', 'user.name=Test', '-c', 'user.email=test@example.invalid',
                        'merge', '--no-ff', '-qm', 'test merge', 'pr'], cwd=self.root, check=True)
        clone = self.root / 'shallow'
        subprocess.run(['git', 'clone', '-q', '--depth=2', '--branch=target',
                        self.root.as_uri(), str(clone)], check=True)
        self.assertEqual(planner.git(clone, 'rev-parse', '--is-shallow-repository').strip(), b'true')
        plan = planner.make_plan(clone, 'affected', base)
        self.assertEqual(plan['mode'], 'affected')
        self.assertEqual(plan['tests'], ['test/consumer_test.dart'])


class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        (self.root / 'test').mkdir()
        (self.root / 'test/a_test.dart').write_text('void main() {}')

    def test_empty_affected_selection_cannot_accidentally_run_every_test(self):
        with self.assertRaises(ValueError):
            runner.command(planner.result('affected', [], []), self.root)
        self.assertIsNone(runner.command(planner.result('none', [], []), self.root))
        self.assertEqual(runner.command(planner.result('full', [], []), self.root)[-1],
                         '--file-reporter=json:artifacts/hosted-quality/tests.jsonl')

    def test_affected_command_uses_explicit_paths_and_existing_native_policy(self):
        command = runner.command(planner.result('affected', ['test/a_test.dart'], []), self.root)
        self.assertEqual(command[-1], 'test/a_test.dart')
        self.assertIn('--no-pub', command)
        self.assertIn('--concurrency=1', command)
        self.assertIn('--dart-define=NATIVE_EXPORT_TEST=true', command)

    def test_missing_unsafe_duplicate_and_external_symlink_tests_are_rejected(self):
        (self.root / 'test/external_test.dart').symlink_to('/etc/hosts')
        for paths in (['test/missing_test.dart'], ['../test/a_test.dart'],
                      ['/test/a_test.dart'], ['test/a_test.dart', 'test/a_test.dart'],
                      ['test/external_test.dart'], ['--help']):
            with self.subTest(paths=paths), self.assertRaises(ValueError):
                runner.command(planner.result('affected', paths, []), self.root)

    def test_runner_preserves_actual_child_failure_and_rejects_wrong_source(self):
        file = self.root / 'plan.json'
        file.write_text(json.dumps({**planner.result('affected', ['test/a_test.dart'], []), 'head': 'qualified'}))
        with patch.object(sys, 'argv', ['run_tests.py', '--plan', str(file)]), \
                patch.object(runner.subprocess, 'check_output', return_value='qualified\n'), \
                patch.object(runner, 'command', return_value=[sys.executable, '-c', 'raise SystemExit(7)']):
            self.assertEqual(runner.main(), 7)
        with patch.object(sys, 'argv', ['run_tests.py', '--plan', str(file)]), \
                patch.object(runner.subprocess, 'check_output', return_value='different\n'), \
                patch.object(runner.subprocess, 'run') as start:
            with self.assertRaises(ValueError):
                runner.main()
            start.assert_not_called()


if __name__ == '__main__':
    unittest.main()

"""Protect historical QA source identities across live application relocations."""
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import sys
import unittest


ROOT = Path(__file__).resolve().parents[2]
PROFILING = ROOT / 'tool/profiling'
if str(PROFILING) not in sys.path:
    sys.path.insert(0, str(PROFILING))
# Declaration retained from the accepted legacy editor source format.
LEGACY_EDITOR = '''class OpenDoodlerApp extends StatefulWidget {
  const OpenDoodlerApp({super.key});
}
'''


def load_preparer(name):
    spec = importlib.util.spec_from_file_location(name, PROFILING / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class HistoricalQaSourcesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.combined = load_preparer('prepare_combined_refactor_qa')
        cls.focus = load_preparer('prepare_text_focus_resize_qa')
        # Public source does not carry private measurement artifacts. Exercise
        # the archived layout and hash contracts with explicit public fixtures.
        cls.combined_proof = {'sourceFiles': {
            'lib/infrastructure/export_service.dart': cls.combined.EXPORT_SHA,
            'lib/presentation/text_editor/text_editor_dialog.dart': 'historical-text-source',
            'lib/domain/project.dart': 'fixture',
            'lib/infrastructure/project_store.dart': 'fixture',
            'lib/presentation/editor_app.dart': 'fixture',
        }}
        cls.focus_proof = {'productionSha256': cls.focus.EXPECTED, 'sourceFiles': {
            cls.focus.FILE: cls.focus.EXPECTED,
            'lib/domain/project.dart': 'fixture',
            'lib/presentation/editor_app.dart': 'fixture',
        }}
        # SHA-256 of the guard from the canonical public base commit 3d852830.
        cls.guard_proof = {'guardSha256': '6f320f7731fd03f8e0e77ac5da6b1d50516c2053332c213f9dae03e65c777308'}
        cls.current_guard = (PROFILING / (
            'combined_qa_logged_missing_codex.dart.template'
        )).read_bytes()

    def test_combined_fingerprints_refer_to_accepted_archive_members(self):
        self.assertEqual(str(self.combined.EXPORT_SOURCE),
                         'lib/infrastructure/export_service.dart')
        self.assertEqual(str(self.combined.TEXT_SOURCE),
                         'lib/presentation/text_editor/text_editor_dialog.dart')
        self.assertEqual(
            self.combined_proof['sourceFiles'][str(self.combined.EXPORT_SOURCE)],
            self.combined.EXPORT_SHA,
        )
        self.assertIn(str(self.combined.TEXT_SOURCE),
                      self.combined_proof['sourceFiles'])

    def test_focus_fingerprint_retains_its_immutable_snapshot_identity(self):
        self.assertEqual(self.focus.FILE,
                         'lib/presentation/text_editor/text_editor_dialog.dart')
        self.assertEqual(self.focus_proof['productionSha256'], self.focus.EXPECTED)
        self.assertEqual(self.focus_proof['sourceFiles'][self.focus.FILE],
                         self.focus.EXPECTED)

    def test_historical_entrypoints_import_members_of_their_frozen_packages(self):
        cases = [
            (self.combined, 'combined_refactor_manual.dart.template',
             self.combined_proof),
            (self.focus, 'text_focus_manual.dart.template', self.focus_proof),
        ]
        for preparer, filename, proof in cases:
            with self.subTest(template=filename):
                template = (PROFILING / filename).read_text()
                self.assertEqual(template.count('@QA_APPLICATION_CLASS@'), 1)
                self.assertNotIn('OpenDoodlerApp', template)
                entry = preparer.render_historical_entrypoint(
                    template, LEGACY_EDITOR,
                )
                imports = re.findall(
                    r"^import 'package:mbsketch/([^']+)';", entry, re.MULTILINE,
                )
                self.assertGreater(len(imports), 0)
                for member in imports:
                    self.assertIn('lib/' + member, proof['sourceFiles'])
                self.assertNotIn('@QA_APPLICATION_CLASS@', entry)
                application = re.search(r'runApp\(const (\w+)\(\)\);', entry)[1]
                self.assertRegex(LEGACY_EDITOR, r'class ' + application + r'\b')
                self.assertEqual(application, 'OpenDoodlerApp')

    def test_entrypoints_reject_missing_or_ambiguous_legacy_applications(self):
        template = 'runApp(const @QA_APPLICATION_CLASS@());'
        for preparer in [self.combined, self.focus]:
            for source in ['', LEGACY_EDITOR + LEGACY_EDITOR,
                           LEGACY_EDITOR.replace('OpenDoodlerApp', 'OtherApp')]:
                with self.subTest(preparer=preparer.__name__, source=source):
                    with self.assertRaisesRegex(ValueError, 'application declaration'):
                        preparer.render_historical_entrypoint(template, source)

    def test_entrypoints_reject_missing_or_repeated_placeholders(self):
        for preparer in [self.combined, self.focus]:
            for template in ['runApp(const MBSketchApp());',
                             '@QA_APPLICATION_CLASS@ @QA_APPLICATION_CLASS@']:
                with self.subTest(preparer=preparer.__name__, template=template):
                    with self.assertRaisesRegex(ValueError, 'placeholder'):
                        preparer.render_historical_entrypoint(template, LEGACY_EDITOR)

    def test_guard_adapter_recovers_exact_bytes_covered_by_existing_proof(self):
        expected = self.guard_proof['guardSha256']
        legacy = self.combined.historical_guard_bytes(self.current_guard, expected)
        self.assertEqual(hashlib.sha256(legacy).hexdigest(), expected)
        self.assertIn(
            b"import 'package:mbsketch/features/script_studio/infrastructure/codex_executable.dart';",
            legacy,
        )
        self.assertEqual(
            self.combined.historical_guard_bytes(legacy, expected), legacy,
        )

    def test_guard_adapter_rejects_tampering_and_wrong_proof(self):
        for source, proof in [
            (self.current_guard + b'\n// changed guard\n',
             self.guard_proof['guardSha256']),
            (self.current_guard, '0' * 64),
        ]:
            with self.subTest(proof=proof):
                with self.assertRaisesRegex(ValueError, 'passive proof'):
                    self.combined.historical_guard_bytes(source, proof)

    def test_guard_adapter_rejects_missing_or_ambiguous_imports(self):
        current = b"import 'package:mbsketch/features/script_studio/data/codex_executable.dart';"
        for source in [self.current_guard.replace(current, b''),
                       self.current_guard + b'\n' + current]:
            with self.subTest(source_size=len(source)):
                with self.assertRaisesRegex(ValueError, 'guard import'):
                    self.combined.historical_guard_bytes(
                        source, self.guard_proof['guardSha256'],
                    )

    def test_shared_current_guard_template_keeps_its_live_source_import(self):
        path = PROFILING / 'combined_qa_logged_missing_codex.dart.template'
        before = path.read_bytes()
        self.combined.historical_guard_bytes(before, self.guard_proof['guardSha256'])
        self.assertEqual(path.read_bytes(), before)
        self.assertIn(
            b"import 'package:mbsketch/features/script_studio/data/codex_executable.dart';",
            before,
        )


if __name__ == '__main__':
    unittest.main()

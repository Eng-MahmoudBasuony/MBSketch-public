"""Protect comparative observers against both reviewed source layouts."""
from pathlib import Path
import hashlib
import re
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
PROFILING = ROOT / 'tool/profiling'
sys.path.insert(0, str(PROFILING))

import artwork_retention_observer
import png_zip_observer
import preview_cleanup_observer
import run_png_file_audit
import run_range_controls_audit
import text_cache_observer
from qa_source_layout import CURRENT_EDITOR_STATE, write_qa_template


SOURCE_PAIRS = {
    'renderer': ('lib/core/rendering/renderer.dart', 'lib/engine/renderer.dart'),
    'export_timeline': ('lib/core/rendering/export_timeline.dart', 'lib/engine/export_timeline.dart'),
    'project': ('lib/core/document/domain/project.dart', 'lib/domain/project.dart'),
    'plan': ('lib/core/rendering/timeline.dart', 'lib/engine/timeline.dart'),
    'view': ('lib/features/timeline_view/presentation/timeline/timeline_view_cubit.dart',
             'lib/features/timeline_view/timeline_view_cubit.dart'),
    'strip': ('lib/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart',
              'lib/presentation/timeline_strip.dart'),
    'editor': (
        'lib/features/editor/presentation/editor_window/editor_app.dart',
        'lib/presentation/editor_app.dart',
    ),
    'artwork': ('lib/core/rendering/artwork.dart', 'lib/engine/artwork.dart'),
    'document': (
        'lib/features/editor/domain/document/editor_cubit.dart',
        'lib/application/editor_cubit.dart',
    ),
    'export': (
        'lib/core/media/export_service.dart',
        'lib/infrastructure/export_service.dart',
    ),
    'timeline': (
        'lib/features/timeline_view/presentation/timeline/timeline_panel.dart',
        'lib/features/timeline_view/timeline_panel.dart',
    ),
    'preview': (
        'lib/features/segment_preview/presentation/preview_range/preview_range_dialog.dart',
        'lib/features/segment_preview/preview_range_dialog.dart',
    ),
    'range': (
        'lib/features/timeline_view/presentation/timeline/widgets/timeline_range_controls.dart',
        'lib/features/timeline_view/timeline_range_controls.dart',
    ),
}


def snapshot(root):
    return {
        file.relative_to(root).as_posix(): hashlib.sha256(file.read_bytes()).hexdigest()
        for file in root.rglob('*') if file.is_file()
    }


def combined_editor(widget, state):
    """Recreate the historical declaration boundaries from current classes."""
    widget = widget[widget.index('class EditorWindow extends StatefulWidget {'):]
    state = state[state.index('class EditorWindowState extends '):]
    return widget + '\n' + state


def sources(root, legacy):
    paths = {}
    for name, pair in SOURCE_PAIRS.items():
        destination = root / pair[int(legacy)]
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes((ROOT / pair[0]).read_bytes())
        paths[name] = destination
    store = (ROOT / 'lib/core/rendering/artwork_store.dart').read_text()
    if legacy:
        entry = paths['artwork']
        body = store.removeprefix("part of 'artwork.dart';")
        entry.write_text(entry.read_text().replace("part 'artwork_store.dart';", body))
    else:
        paths['artwork'] = paths['artwork'].with_name('artwork_store.dart')
        paths['artwork'].write_text(store)
    state = (ROOT / CURRENT_EDITOR_STATE).read_text()
    if legacy:
        # Exercise the old single-library boundaries with the same disposal
        # and timeline code that the current implementation uses.
        entry = paths['editor']
        entry.write_text(combined_editor(entry.read_text(), state))
        # Import-adaptation discovery needs only the archived app declaration.
        # Full frozen-source coverage is recorded separately in the ignored receipt.
        with paths['editor'].open('a') as output:
            output.write('\nclass OpenDoodlerApp extends StatefulWidget {}\n')
    else:
        paths['editor'] = root / CURRENT_EDITOR_STATE
        paths['editor'].write_text(state)
        bootstrap = root / 'lib/app/bootstrap/mbsketch_app.dart'
        bootstrap.parent.mkdir(parents=True, exist_ok=True)
        bootstrap.write_bytes((ROOT / 'lib/app/bootstrap/mbsketch_app.dart').read_bytes())
    return paths


class ComparativeObserverLayoutsTest(unittest.TestCase):
    def test_png_observer_and_file_audit_preserve_policy_in_each_layout(self):
        for legacy in [False, True]:
            for installer in [png_zip_observer.install,
                              lambda root: run_png_file_audit.install(root, False)]:
                with self.subTest(legacy=legacy, installer=installer):
                    with tempfile.TemporaryDirectory() as folder:
                        root = Path(folder)
                        paths = sources(root, legacy)
                        original = paths['export'].read_text()
                        installer(root)
                        observed = paths['export'].read_text()
                        self.assertEqual(observed.count('final encoded = ZipEncoder().encode(archive);'), 1)
                        self.assertEqual(observed.count('final result = Uint8List.fromList(encoded);'), 1)
                        self.assertIn('256 * 1024 * 1024', observed)
                        self.assertEqual(observed.count('image.dispose();'), original.count('image.dispose();'))
                        start, end = '  ExportService(', '  Future<Uint8List> pngSequence('
                        self.assertEqual(
                            observed[observed.index(start):observed.index(end)],
                            original[original.index(start):original.index(end)],
                        )
                        self.assertFalse((root / SOURCE_PAIRS['export'][int(not legacy)]).exists())

    def test_retention_and_cache_observers_keep_source_owners_in_each_layout(self):
        for legacy in [False, True]:
            for installer in [artwork_retention_observer.install,
                              text_cache_observer.install,
                              preview_cleanup_observer.install]:
                with self.subTest(legacy=legacy, installer=installer.__module__):
                    with tempfile.TemporaryDirectory() as folder:
                        root = Path(folder)
                        paths = sources(root, legacy)
                        original_store = paths['artwork'].read_text()
                        original = paths['editor'].read_text()
                        installer(root)
                        observed = paths['editor'].read_text()
                        for call in ['audio.dispose()', 'startupAudio.dispose()',
                                     'editor.close()', 'art.dispose()',
                                     'exportClosing.whenComplete(art.dispose)']:
                            self.assertEqual(observed.count(call), original.count(call), call)
                        self.assertEqual(observed.count('Map<String, Future<dynamic>>? previewAuditCleanup;'), 1)
                        if not legacy:
                            self.assertIn("export 'editor_window_state.dart' show previewAuditCleanup;",
                                          (root / SOURCE_PAIRS['editor'][0]).read_text())
                        if installer == artwork_retention_observer.install:
                            artwork = paths['artwork'].read_text()
                            document = paths['document'].read_text()
                            self.assertEqual(artwork.replace(artwork_retention_observer.ARTWORK + '\n', '', 1),
                                             original_store)
                            self.assertEqual(document.replace(artwork_retention_observer.EDITOR + '\n', '', 1),
                                             (ROOT / SOURCE_PAIRS['document'][0]).read_text())
                        elif installer == text_cache_observer.install:
                            self.assertEqual(paths['artwork'].read_text().count('auditTextCacheKey'), 1)
                        with self.assertRaises(ValueError):
                            installer(root)

    def test_pre_split_feature_layout_keeps_probes_in_entry(self):
        for installer, marker in [
            (preview_cleanup_observer.install, 'Map<String, Future<dynamic>>? previewAuditCleanup;'),
            (run_range_controls_audit.instrument, 'final w11BuildCounts ='),
        ]:
            with self.subTest(installer=installer), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                paths = sources(root, False)
                entry = root / SOURCE_PAIRS['editor'][0]
                entry.write_text(combined_editor(entry.read_text(), paths['editor'].read_text()))
                paths['editor'].unlink()
                installer(root)
                self.assertEqual(entry.read_text().count(marker), 1)
                self.assertFalse(paths['editor'].exists())

    def test_range_counter_imports_resolve_to_the_instrumented_checkout(self):
        for legacy in [False, True]:
            with self.subTest(legacy=legacy), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                paths = sources(root, legacy)
                original = paths['editor'].read_text()
                run_range_controls_audit.instrument(root)
                editor = paths['editor'].read_text()
                self.assertEqual(editor.count('final w11BuildCounts ='), 1)
                if not legacy:
                    self.assertIn("export 'editor_window_state.dart' show w11BuildCounts;",
                                  (root / SOURCE_PAIRS['editor'][0]).read_text())
                self.assertEqual(editor.count("w11Build('rangeOwner');"), 1)
                for token in ['ProjectPlan.build(', 'art.dispose()', 'ticker.dispose()']:
                    self.assertEqual(editor.count(token), original.count(token))
                expected = paths['editor'].relative_to(root / 'lib').as_posix()
                for name, marker in [('timeline', 'panel'), ('preview', 'dialog'), ('range', 'rangeWidget')]:
                    observed = paths[name].read_text()
                    imported = re.findall(r"import 'package:mbsketch/([^']+)' show w11Build;", observed)
                    self.assertEqual(imported, [expected])
                    self.assertTrue((root / 'lib' / imported[0]).is_file())
                    self.assertEqual(observed.count(f"w11Build('{marker}');"), 1)
                before_repeat = snapshot(root)
                with self.assertRaises(ValueError):
                    run_range_controls_audit.instrument(root)
                self.assertEqual(snapshot(root), before_repeat)

    def test_runner_templates_keep_current_bytes_and_resolve_legacy_members(self):
        templates = ['range_controls.dart.template', 'range_resize.dart.template',
                     'png_file.dart.template']
        for legacy in [False, True]:
            for template in templates:
                with self.subTest(legacy=legacy, template=template):
                    with tempfile.TemporaryDirectory() as folder:
                        root = Path(folder)
                        sources(root, legacy)
                        source = PROFILING / template
                        destination = root / 'generated.dart'
                        original = source.read_bytes()
                        write_qa_template(source, destination, root)
                        generated = destination.read_text()
                        if not legacy:
                            self.assertEqual(destination.read_bytes(), original)
                        for relative in re.findall(r"import 'package:mbsketch/([^']+)'", generated):
                            self.assertTrue((root / 'lib' / relative).is_file(), relative)
                        if legacy and template.startswith('range_'):
                            self.assertIn('const OpenDoodlerApp(', generated)
                            self.assertNotIn('app/bootstrap/mbsketch_app.dart', generated)

    def test_missing_store_part_does_not_modify_the_checkout(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            sources(root, False)['artwork'].unlink()
            before = snapshot(root)
            for install in (text_cache_observer.install, artwork_retention_observer.install):
                with self.assertRaises(ValueError):
                    install(root)
                self.assertEqual(snapshot(root), before)

    def test_ambiguous_layout_is_rejected_before_the_first_source_is_modified(self):
        installers = [
            png_zip_observer.install,
            lambda root: run_png_file_audit.install(root, False),
            artwork_retention_observer.install,
            text_cache_observer.install,
            preview_cleanup_observer.install,
            run_range_controls_audit.instrument,
        ]
        for installer in installers:
            with self.subTest(installer=installer), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                sources(root, False)
                sources(root, True)
                before = snapshot(root)
                with self.assertRaises(ValueError):
                    installer(root)
                self.assertEqual(snapshot(root), before)


if __name__ == '__main__':
    unittest.main()

"""Verify archived QA layout compatibility without compiling or launching apps."""
import importlib.util
from pathlib import Path
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / 'tool/profiling/qa_source_layout.py'
spec = importlib.util.spec_from_file_location('qa_source_layout_tests', HELPER)
layout_tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(layout_tools)


def write(root, relative, content='// fixture\n'):
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)
    return path


def source_fixture(root, legacy, application=None):
    application = application or ('OpenDoodlerApp' if legacy else 'MBSketchApp')
    declaration = f'class {application} extends StatefulWidget {{}}\n'
    if legacy:
        write(root, 'lib/presentation/editor_app.dart', declaration)
        for path in [
            'domain/project.dart', 'infrastructure/project_store.dart',
            'presentation/layers/layer_header.dart',
            'presentation/layers/layer_timing_fields.dart',
            'features/drawing/drawing_surface.dart',
            'application/drawing_order_cubit.dart', 'engine/timeline.dart',
            'engine/renderer.dart',
        ]:
            write(root, 'lib/' + path)
    else:
        write(root, 'lib/features/editor/presentation/editor_window/editor_app.dart')
        write(root, 'lib/app/bootstrap/mbsketch_app.dart', declaration)
        for path in [
            'core/document/domain/project.dart',
            'features/project_files/data/project_store.dart',
            'features/layers/presentation/layer_panel/widgets/layer_header.dart',
            'features/layers/presentation/layer_panel/widgets/layer_timing_fields.dart',
            'features/drawing/presentation/drawing_canvas/drawing_surface.dart',
            'features/drawing_order/presentation/order_editor/drawing_order_cubit.dart',
            'core/rendering/timeline.dart', 'core/rendering/renderer.dart',
        ]:
            write(root, 'lib/' + path)
    write(root, 'lib/focus_qa_paths.dart')


class SourceLayoutAdaptersTests(unittest.TestCase):
    def test_pre_split_feature_imports_in_archived_worktree(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            current = 'features/editor/domain/document/editor_cubit.dart'
            archived = 'features/editor/application/editor_cubit.dart'
            write(root, 'lib/' + archived)
            source = f"import 'package:mbsketch/{current}' show EditorCubit;\n"
            self.assertEqual(layout_tools.adapt_dart_template(root, source),
                             source.replace(current, archived))
            write(root, 'lib/' + current)
            with self.assertRaisesRegex(ValueError, 'ambiguous'):
                layout_tools.adapt_dart_template(root, source)

    def test_detects_current_and_both_existing_legacy_application_names(self):
        for legacy, application in [
            (False, 'MBSketchApp'),
            (True, 'OpenDoodlerApp'),
            (True, 'MBSketchApp'),
        ]:
            with self.subTest(legacy=legacy, application=application):
                with tempfile.TemporaryDirectory() as folder:
                    root = Path(folder)
                    source_fixture(root, legacy, application)
                    layout = layout_tools.detect_source_layout(root)
                    self.assertEqual(layout.legacy, legacy)
                    self.assertEqual(layout.application_class, application)
                    expected = layout_tools.LEGACY_EDITOR if legacy else layout_tools.CURRENT_EDITOR
                    self.assertEqual(layout.editor, root / expected)

    def test_split_state_is_the_only_instrumentation_owner(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, False)
            entry = root / layout_tools.CURRENT_EDITOR
            state = write(root, layout_tools.CURRENT_EDITOR_STATE,
                          'class EditorWindowState extends State<EditorWindow> {}\n')
            with self.assertRaisesRegex(ValueError, 'layout'):
                layout_tools.detect_source_layout(root)
            entry.write_text("import 'editor_window_state.dart';\n"
                             "class EditorWindow extends StatefulWidget {}\n")
            layout = layout_tools.detect_source_layout(root)
            self.assertEqual(layout.editor, state)
            self.assertEqual(layout.editor_relative, layout_tools.CURRENT_EDITOR_STATE)
            self.assertFalse(layout.legacy)
            state.unlink()
            with self.assertRaisesRegex(ValueError, 'layout'):
                layout_tools.detect_source_layout(root)

    def test_detect_rejects_missing_mixed_and_incomplete_layouts(self):
        cases = [[], [layout_tools.CURRENT_EDITOR],
                 [layout_tools.CURRENT_EDITOR, layout_tools.LEGACY_EDITOR],
                 [layout_tools.LEGACY_EDITOR, layout_tools.CURRENT_APPLICATION]]
        for files in cases:
            with self.subTest(files=files):
                with tempfile.TemporaryDirectory() as folder:
                    root = Path(folder)
                    for path in files:
                        write(root, path)
                    with self.assertRaisesRegex(ValueError, 'layout'):
                        layout_tools.detect_source_layout(root)

    def test_detect_rejects_unknown_and_duplicate_application_declarations(self):
        for declaration in [
            'class OtherApp extends StatefulWidget {}',
            'class MBSketchApp extends StatefulWidget {}\n' * 2,
        ]:
            with tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                source_fixture(root, False)
                write(root, layout_tools.CURRENT_APPLICATION, declaration)
                with self.assertRaisesRegex(ValueError, 'application declaration'):
                    layout_tools.detect_source_layout(root)

    def test_file_resolver_supports_partial_observer_fixtures(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            current, legacy = 'lib/core/rendering/artwork.dart', 'lib/engine/artwork.dart'
            write(root, current)
            self.assertEqual(layout_tools.resolve_source_file(root, current, legacy), root / current)
            write(root, legacy)
            with self.assertRaisesRegex(ValueError, 'ambiguous'):
                layout_tools.resolve_source_file(root, current, legacy)
            (root / current).unlink()
            self.assertEqual(layout_tools.resolve_source_file(root, current, legacy), root / legacy)

    def test_current_templates_keep_exact_generated_text(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, False)
            layout = layout_tools.detect_source_layout(root)
            for name in ['drawing_order', 'layer_reveal']:
                template = (ROOT / 'tool/profiling' / (name + '.dart.template')).read_text()
                self.assertEqual(layout.adapt_legacy_main(template), template)
                self.assertEqual(layout_tools.adapt_dart_template(root, template), template)

    def test_legacy_templates_use_real_members_and_declared_constructor(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            layout = layout_tools.detect_source_layout(root)
            for name in ['drawing_order', 'layer_reveal']:
                template = (ROOT / 'tool/profiling' / (name + '.dart.template')).read_text()
                entry = layout.adapt_legacy_main(template)
                self.assertNotIn('app/bootstrap/mbsketch_app.dart', entry)
                self.assertIn("import 'domain/project.dart';", entry)
                self.assertIn('const OpenDoodlerApp()', entry)
                self.assertNotIn('const MBSketchApp()', entry)
                self.assertIn('@CONTAINER@', entry)
                self.assertIn('@COMMIT@', entry)

    def test_optional_draft_imports_use_the_selected_source_layout(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            template = (ROOT / 'tool/profiling/drawing_order.dart.template').read_text()
            template = template.replace('@DRAFT_IMPORT@',
                "import 'features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';\n"
                "import 'core/rendering/timeline.dart';")
            entry = layout_tools.detect_source_layout(root).adapt_legacy_main(template)
            self.assertIn("import 'application/drawing_order_cubit.dart';", entry)
            self.assertIn("import 'engine/timeline.dart';", entry)

    def test_headless_imports_preserve_aliases_and_provenance_literals(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write(root, 'lib/domain/project.dart')
            write(root, 'lib/engine/renderer.dart')
            source = (
                "import 'package:mbsketch/core/document/domain/project.dart' show DoodleProject;\n"
                "import 'package:mbsketch/core/rendering/renderer.dart' as renderer;\n"
                "const archivedKey = 'lib/core/rendering/renderer.dart';\n"
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn("project.dart' show DoodleProject;", adapted)
            self.assertIn("engine/renderer.dart' as renderer;", adapted)
            self.assertIn("const archivedKey = 'lib/core/rendering/renderer.dart';", adapted)

    def test_nonconst_application_calls_rebind_without_changing_arguments(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            source = (
                "import 'app/bootstrap/mbsketch_app.dart';\n"
                'runApp(MBSketchApp(initialAppearance: appearance));\n'
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn('runApp(OpenDoodlerApp(initialAppearance: appearance));', adapted)

    def test_constructor_arguments_are_preserved(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            source = (
                "import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';\n"
                "import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';\n"
                'await tester.pumpWidget(const MBSketchApp(showDemo: true));\n'
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn('const OpenDoodlerApp(showDemo: true)', adapted)

    def test_bootstrap_only_import_rebinds_to_the_legacy_application_library(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            source = (
                "import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';\n"
                'runApp(const MBSketchApp());\n'
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn("import 'package:mbsketch/presentation/editor_app.dart';", adapted)
            self.assertIn('const OpenDoodlerApp()', adapted)

    def test_filtered_editor_import_does_not_hide_the_application(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            source = (
                "import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';\n"
                "import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart' show EditorWindow;\n"
                'runApp(const MBSketchApp());\n'
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn("import 'package:mbsketch/presentation/editor_app.dart';", adapted)
            self.assertIn("editor_app.dart' show EditorWindow;", adapted)

    def test_aliased_filtered_bootstrap_keeps_namespace_and_application_filter(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, True)
            source = (
                "import 'package:mbsketch/app/bootstrap/mbsketch_app.dart' as app show MBSketchApp;\n"
                "import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';\n"
                'runApp(const app.MBSketchApp(showDemo: true));\n'
            )
            adapted = layout_tools.adapt_dart_template(root, source)
            self.assertIn("editor_app.dart' as app show OpenDoodlerApp;", adapted)
            self.assertIn('const app.OpenDoodlerApp(showDemo: true)', adapted)

    def test_mixed_and_missing_real_imports_are_rejected(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write(root, 'lib/domain/project.dart')
            write(root, 'lib/core/rendering/renderer.dart')
            source = (
                "import 'package:mbsketch/core/document/domain/project.dart';\n"
                "import 'package:mbsketch/core/rendering/renderer.dart';\n"
            )
            with self.assertRaisesRegex(ValueError, 'Mixed'):
                layout_tools.adapt_dart_template(root, source)
            (root / 'lib/core/rendering/renderer.dart').unlink()
            with self.assertRaisesRegex(ValueError, 'layout'):
                layout_tools.adapt_dart_template(root, source)

    def test_shared_writer_keeps_current_and_plain_fixture_bytes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            source_fixture(root, False)
            template = root / 'template.dart'
            destination = root / 'output.dart'
            for data in [b'fixture\r\n',
                         b"import 'package:mbsketch/core/document/domain/project.dart';\r\n"]:
                template.write_bytes(data)
                layout_tools.write_qa_template(template, destination, root)
                self.assertEqual(destination.read_bytes(), data)
            self.assertEqual(layout_tools.adapt_dart_template('/nonexistent', 'fixture'), 'fixture')


if __name__ == '__main__':
    unittest.main()

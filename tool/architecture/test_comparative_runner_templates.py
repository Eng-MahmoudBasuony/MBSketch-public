"""Comparative QA runners adapt actual templates without changing measurements."""

from contextlib import ExitStack, redirect_stdout
import importlib
import io
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import types
import unittest
from unittest.mock import Mock, patch


ROOT = Path(__file__).resolve().parents[2]
PROFILING = ROOT / 'tool/profiling'
if str(PROFILING) not in sys.path:
    sys.path.insert(0, str(PROFILING))

# Fixtures model the source members that these six real templates consume.
# They deliberately do not reuse the adapter's mapping implementation.
LEGACY_IMPORTS = {
    'core/document/domain/project.dart': 'domain/project.dart',
    'core/document/domain/text_format.dart': 'domain/text_format.dart',
    'core/document/domain/text_language_fonts.dart': 'domain/text_language_fonts.dart',
    'core/document/domain/raster_artwork.dart': 'domain/raster_artwork.dart',
    'core/rendering/artwork.dart': 'engine/artwork.dart',
    'core/rendering/timeline.dart': 'engine/timeline.dart',
    'core/rendering/renderer.dart': 'engine/renderer.dart',
    'core/rendering/export_timeline.dart': 'engine/export_timeline.dart',
    'core/media/export_service.dart': 'infrastructure/export_service.dart',
    'features/editor/domain/document/editor_cubit.dart': 'application/editor_cubit.dart',
    'app/bootstrap/mbsketch_app.dart': 'presentation/editor_app.dart',
    'features/editor/presentation/editor_window/editor_app.dart': 'presentation/editor_app.dart',
    'features/timeline_view/domain/sessions/playback_scope_cubit.dart': 'features/timeline_view/playback_scope_cubit.dart',
    'features/timeline_view/presentation/timeline/timeline_panel.dart': 'features/timeline_view/timeline_panel.dart',
    'features/timeline_view/presentation/timeline/timeline_view_cubit.dart': 'features/timeline_view/timeline_view_cubit.dart',
    'features/text_editing/presentation/text_editor/text_editor_dialog.dart': 'presentation/text_editor/text_editor_dialog.dart',
}

CASES = [
    ('run_png_zip_audit', 'png_zip', ['--focus-long']),
    ('run_text_cache_audit', 'text_cache', ['--memory-probe', '--steady-check']),
    ('run_artwork_retention_audit', 'artwork_retention', ['--memory-probe']),
    ('run_swatch_audit', 'swatch_consumers', ['--resize']),
    ('run_preview_start_audit', 'preview_start', ['--batches', '2', '--memory-probe']),
    ('run_foreground_diagnostic', 'foreground_diagnostic', ['--case', 'fixtures']),
]
PACKAGE_IMPORT = re.compile(r"(?m)^import ['\"]package:mbsketch/([^'\"]+)['\"]")
DIRECTIVE = re.compile(r"(?m)^import ['\"][^'\"]+['\"][^;\n]*;\n?")


def measurement_body(source):
    body = DIRECTIVE.sub('', source)
    return re.sub(r'\bconst OpenDoodlerApp(?=\s*\()', 'const MBSketchApp', body).lstrip()


class DriveProcess:
    def __init__(self, failed):
        self.stdout = io.StringIO('diagnostic fixture output\n')
        self.code = 1 if failed else 0

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.stdout.close()

    def wait(self):
        return self.code


class ComparativeRunnerTemplates(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='comparative-runner-layout-')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.current = self.root / 'current-checkout'
        self.legacy = self.root / 'legacy-checkout'
        for checkout in (self.current, self.legacy):
            checkout.mkdir()
            (checkout / 'pubspec.yaml').write_text('name: mbsketch\n')
        for _module, template_name, _flags in CASES:
            source = (PROFILING / f'{template_name}.dart.template').read_text()
            for relative in PACKAGE_IMPORT.findall(source):
                for checkout, name in (
                    (self.current, relative),
                    (self.legacy, LEGACY_IMPORTS[relative]),
                ):
                    path = checkout / 'lib' / name
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_text('// existing QA dependency\n')
        (self.current / 'lib/app/bootstrap/mbsketch_app.dart').write_text(
            'class MBSketchApp extends StatefulWidget {}\n')
        (self.current / 'lib/features/editor/presentation/editor_window/editor_app.dart').write_text(
            'class EditorWindow extends StatefulWidget {}\n')
        (self.legacy / 'lib/presentation/editor_app.dart').write_text(
            'class OpenDoodlerApp extends StatefulWidget {}\n'
            'class EditorWindow extends StatefulWidget {}\n')
        self.runner = self.root / 'native-runner'
        (self.runner / 'integration_test').mkdir(parents=True)
        (self.runner / 'test_driver').mkdir()
        self.window = self.runner / 'macos/Runner/MainFlutterWindow.swift'
        self.window.parent.mkdir(parents=True)
        self.original_window = '    RegisterGeneratedPlugins(registry: flutterViewController)\n'
        self.original_dependency = f'    path: {ROOT}\n'
        self.output = self.root / 'output $ receipt.json'

    def invoke(self, case, checkout, *, fail_drive=False, expected_error=None):
        module_name, template_name, flags = case
        module = importlib.import_module(module_name)
        dependency = self.runner / 'pubspec.yaml'
        dependency.write_text(self.original_dependency)
        self.window.write_text(self.original_window)
        audit = types.SimpleNamespace(
            RUNNER=self.runner,
            owned_processes=Mock(return_value={111}),
            retire=Mock(),
        )
        spec = types.SimpleNamespace(loader=types.SimpleNamespace(exec_module=lambda _: None))
        source_before = {p: p.read_bytes() for p in checkout.rglob('*') if p.is_file()}
        commands = []
        native_during_drive = []

        def subprocess_run(command, **_kwargs):
            commands.append(command)
            if command[:2] == ['flutter', 'drive']:
                native_during_drive.append(self.window.read_bytes())
                if fail_drive:
                    raise subprocess.CalledProcessError(1, command)
            return subprocess.CompletedProcess(command, 0)

        def subprocess_popen(command, **_kwargs):
            commands.append(command)
            native_during_drive.append(self.window.read_bytes())
            return DriveProcess(fail_drive)

        argv = [module_name, '--checkout', str(checkout), '--output', str(self.output), *flags]
        with ExitStack() as stack:
            stack.enter_context(patch('sys.argv', argv))
            stack.enter_context(patch.object(module.importlib.util, 'spec_from_file_location', return_value=spec))
            stack.enter_context(patch.object(module.importlib.util, 'module_from_spec', return_value=audit))
            stack.enter_context(patch.object(module.subprocess, 'run', side_effect=subprocess_run))
            stack.enter_context(patch.object(module.subprocess, 'Popen', side_effect=subprocess_popen))
            if module_name == 'run_preview_start_audit':
                stack.enter_context(patch.object(module.preview_cleanup_observer, 'install'))
            stack.enter_context(redirect_stdout(io.StringIO()))
            if expected_error:
                with self.assertRaises(expected_error):
                    module.main()
            else:
                module.main()

        audit.retire.assert_called_once_with({111})
        self.assertEqual({p: p.read_bytes() for p in checkout.rglob('*') if p.is_file()}, source_before)
        if module_name == 'run_preview_start_audit':
            # Preserve this runner's established dependency lifetime unchanged.
            self.assertEqual(dependency.read_text(), f'    path: {checkout.resolve()}\n')
        else:
            self.assertEqual(dependency.read_text(), self.original_dependency)
        self.assertEqual(self.window.read_text(), self.original_window)
        if expected_error is ValueError:
            self.assertEqual(native_during_drive, [])
            return None
        generated = self.runner / f'integration_test/{template_name}_test.dart'
        drivers = {
            'swatch_consumers': 'swatch_driver.dart',
            'png_zip': 'png_zip_driver.dart',
            'text_cache': 'text_cache_driver.dart',
            'artwork_retention': 'artwork_retention_driver.dart',
            'preview_start': 'preview_start_driver.dart',
            'foreground_diagnostic': 'foreground_diagnostic_driver.dart',
        }
        return {
            'generated': generated.read_bytes(),
            'driver': (self.runner / 'test_driver' / drivers[template_name]).read_bytes(),
            'drive': next(command for command in commands if command[:2] == ['flutter', 'drive']),
            'native': native_during_drive,
        }

    def test_each_actual_template_preserves_current_bytes_and_rebinds_legacy_only(self):
        for case in CASES:
            with self.subTest(runner=case[0]):
                current = self.invoke(case, self.current)
                legacy = self.invoke(case, self.legacy)
                original = (PROFILING / f'{case[1]}.dart.template').read_bytes()
                self.assertEqual(current['generated'], original)
                self.assertEqual(measurement_body(legacy['generated'].decode()), measurement_body(original.decode()))
                self.assertEqual(current['driver'], legacy['driver'])
                self.assertEqual(current['drive'], legacy['drive'])
                self.assertEqual(current['native'], legacy['native'])
                for relative in PACKAGE_IMPORT.findall(legacy['generated'].decode()):
                    self.assertTrue((self.legacy / 'lib' / relative).is_file(), relative)
                if case[1] != 'png_zip':
                    self.assertIn('const OpenDoodlerApp(showDemo: true)', legacy['generated'].decode())
                    self.assertNotIn('app/bootstrap/mbsketch_app.dart', legacy['generated'].decode())

    def test_failed_drive_preserves_owned_cleanup_and_restores_each_runner_boundary(self):
        for case in CASES:
            with self.subTest(runner=case[0]):
                expected = RuntimeError if case[0] == 'run_foreground_diagnostic' else subprocess.CalledProcessError
                self.invoke(case, self.legacy, fail_drive=True, expected_error=expected)
                self.assertFalse(self.output.exists())

    def test_missing_legacy_import_rejects_before_drive_and_still_retires_runner(self):
        (self.legacy / 'lib/engine/renderer.dart').unlink()
        self.invoke(CASES[0], self.legacy, expected_error=ValueError)
        self.assertFalse(self.output.exists())


if __name__ == '__main__':
    unittest.main()

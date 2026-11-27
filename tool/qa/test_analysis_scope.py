"""Verify archived review code is excluded while application/test errors remain visible."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from urllib.parse import urljoin


ROOT = Path(__file__).resolve().parents[2]


class AnalysisScopeTest(unittest.TestCase):
    def test_review_exclusion_preserves_source_diagnostics(self):
        dart = shutil.which('dart')
        self.assertIsNotNone(dart, 'Run with the Flutter/Dart SDK on PATH')
        package_file = ROOT / '.dart_tool/package_config.json'
        packages = json.loads(package_file.read_text())
        for package in packages['packages']:
            package['rootUri'] = urljoin(package_file.as_uri(), package['rootUri'])
        with tempfile.TemporaryDirectory(prefix='mbsketch-analysis-scope-') as directory:
            probe = Path(directory)
            shutil.copy2(ROOT / 'analysis_options.yaml', probe / 'analysis_options.yaml')
            (probe / '.dart_tool').mkdir()
            (probe / '.dart_tool/package_config.json').write_text(json.dumps(packages))
            paths = ('lib/probe.dart', 'test/probe.dart', 'artifacts/review/probe.dart')
            for relative in paths:
                file = probe / relative
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text('void main() { missingProbeSymbol(); }\n')
            result = subprocess.run(
                [dart, 'analyze', '--format=machine', str(probe)],
                capture_output=True, text=True, timeout=60,
                env={**os.environ, 'DART_SUPPRESS_ANALYTICS': 'true'},
            )
            diagnostics = result.stdout + result.stderr
            self.assertNotEqual(result.returncode, 0, diagnostics)
            self.assertIn(str(probe / paths[0]), diagnostics)
            self.assertIn(str(probe / paths[1]), diagnostics)
            self.assertNotIn(str(probe / paths[2]), diagnostics)
            self.assertEqual(diagnostics.count('UNDEFINED_FUNCTION'), 2, diagnostics)


if __name__ == '__main__':
    unittest.main()

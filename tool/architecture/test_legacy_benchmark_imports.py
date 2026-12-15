"""Frozen renderer archives retain their identity across source relocations."""
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[2]
# This test lives under tool/architecture in the accepted source tree.
MODULE_PATH = ROOT / 'tool/video_annotation/benchmark_ink_extraction.py'


def load_module():
    spec = importlib.util.spec_from_file_location('legacy_renderer_benchmark', MODULE_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class LegacyBenchmarkImports(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.module = load_module()
        for path in [
            'lib/core/document/domain/project.dart',
            'lib/core/rendering/artwork.dart',
            'lib/core/rendering/renderer.dart',
            'lib/core/rendering/assets/personal_brand_assets.dart',
        ]:
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text('// current shared dependency\n')
        self.originals = {
            'lib/engine/renderer.dart': "import '../domain/project.dart';\nimport 'artwork.dart';\nimport 'brand_signature.dart';\nimport 'dart:ui';\nclass OriginalRenderer {}\n",
            'lib/engine/brand_signature.dart': "import '../domain/project.dart';\nimport 'artwork.dart';\nimport '../infrastructure/personal_brand_assets.dart';\nclass OriginalSignature {}\n",
        }
        self.archive = self.root / 'baseline/source-before.zip'
        self.archive.parent.mkdir()
        with zipfile.ZipFile(self.archive, 'w') as archive:
            for name, text in self.originals.items():
                archive.writestr(name, text)
        self.manifest = self.archive.parent / 'manifest.json'
        self.manifest.write_text(json.dumps({'files': {
            name: hashlib.sha256(text.encode()).hexdigest()
            for name, text in self.originals.items()
        }}))
        self.output = self.root / 'output'
        self.output.mkdir()

    def test_legacy_archive_keys_and_bodies_survive_current_dependency_binding(self):
        frozen = {path: path.read_bytes() for path in [self.archive, self.manifest]}
        with patch.object(self.module, 'ROOT', self.root):
            provenance = self.module.prepare_renderer(self.archive, self.output)
        renderer = (self.output / 'before_renderer.dart').read_text()
        helper = (self.output / 'before_brand_signature.dart').read_text()
        self.assertIn("'package:mbsketch/core/document/domain/project.dart'", renderer)
        self.assertIn("'package:mbsketch/core/rendering/artwork.dart'", renderer)
        self.assertIn("'before_brand_signature.dart'", renderer)
        self.assertIn("'package:mbsketch/core/rendering/assets/personal_brand_assets.dart'", helper)
        strip = lambda text: re.sub(r'(?m)^import [^;]+;\n', '', text)
        self.assertEqual(strip(renderer), strip(self.originals['lib/engine/renderer.dart']))
        self.assertEqual(strip(helper), strip(self.originals['lib/engine/brand_signature.dart']))
        self.assertEqual(provenance['baselineRendererSha256'], hashlib.sha256(self.originals['lib/engine/renderer.dart'].encode()).hexdigest())
        for path, data in frozen.items():
            self.assertEqual(path.read_bytes(), data)

    def test_current_compositor_parts_are_included_in_provenance(self):
        folder = self.root / 'lib/core/rendering'
        (folder / 'renderer.dart').write_text("part 'scene_painter.dart';\n")
        source = b'// scene painting'
        (folder / 'scene_painter.dart').write_bytes(source)
        with patch.object(self.module, 'ROOT', self.root):
            info = self.module.prepare_renderer(self.archive, self.output)
        self.assertEqual(info['currentRendererPartHashes'], {
            'scene_painter.dart': hashlib.sha256(source).hexdigest(),
        })

    def test_changed_frozen_source_is_rejected_without_changing_manifest(self):
        data = self.manifest.read_bytes()
        with zipfile.ZipFile(self.archive, 'w') as archive:
            for name, text in self.originals.items():
                archive.writestr(name, text + '// changed\n')
        with patch.object(self.module, 'ROOT', self.root):
            with self.assertRaisesRegex(ValueError, 'hash mismatch'):
                self.module.prepare_renderer(self.archive, self.output)
        self.assertEqual(self.manifest.read_bytes(), data)
        self.assertEqual(list(self.output.iterdir()), [])

    def test_missing_current_dependency_is_rejected_instead_of_silently_omitted(self):
        (self.root / 'lib/core/rendering/artwork.dart').unlink()
        with patch.object(self.module, 'ROOT', self.root):
            with self.assertRaisesRegex(ValueError, 'Missing current renderer dependency'):
                self.module.prepare_renderer(self.archive, self.output)
        self.assertEqual(list(self.output.iterdir()), [])


if __name__ == '__main__':
    unittest.main()

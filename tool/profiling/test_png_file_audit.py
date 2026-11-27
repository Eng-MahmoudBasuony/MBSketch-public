"""Contracts for QA-only native ZIP instrumentation."""
import tempfile
import unittest
from pathlib import Path
import run_png_file_audit as audit


class ObserverTests(unittest.TestCase):
    def test_refuses_production(self):
        with self.assertRaises(ValueError):
            audit.install(audit.ROOT, False)

    def test_reference_keeps_encoding_without_mid_assembly_probe(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'lib/infrastructure/export_service.dart'
            path.parent.mkdir(parents=True)
            original = (audit.ROOT / 'lib/infrastructure/export_service.dart').read_text()
            path.write_text(original)
            audit.install(Path(directory), False)
            text = path.read_text()
            self.assertIn('ZipEncoder().encode(archive)', text)
            self.assertIn('Uint8List.fromList(encoded)', text)
            self.assertNotIn("await observe('afterZip'", text)
            self.assertIn('256 * 1024 * 1024', text)
            self.assertIn('image.dispose();', text)
            with self.assertRaises(ValueError):
                audit.install(Path(directory), False)

    def test_candidate_has_no_return_copy(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'lib/infrastructure/export_service.dart'
            path.parent.mkdir(parents=True)
            original = (audit.ROOT / 'lib/infrastructure/export_service.dart').read_text()
            path.write_text(original.replace('return Uint8List.fromList(ZipEncoder().encode(archive));',
                                             'return await encodePngArchive(archive);'))
            audit.install(Path(directory), True)
            text = path.read_text()
            self.assertIn('final result = await encodePngArchive(archive);', text)
            self.assertNotIn('Uint8List.fromList(encoded)', text)
            self.assertIn('if (cancelled) throw ExportCancelled();', text)
            self.assertIn('image.dispose();', text)


if __name__ == '__main__':
    unittest.main()

import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location(
    'remainder_compare', Path(__file__).resolve().parents[1] /
    'compare_presentation_remainder_captures.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class ComparisonTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.reference = Path(self.temp.name) / 'reference'
        self.candidate = Path(self.temp.name) / 'candidate'
        for directory in [self.reference, self.candidate]:
            directory.mkdir()
            captures = []
            for index in range(64):
                raw = f'fixture-image-{index}'.encode()
                name = f'case-{index}'
                (directory / f'{name}.png').write_bytes(raw)
                captures.append({'name': name,
                                 'pngSha256': hashlib.sha256(raw).hexdigest(),
                                 'rgbaSha256': f'fixture-rgba-{index}',
                                 'rect': [0, 0, 300, 60],
                                 'observations': {'focus': False}})
            (directory / 'manifest.json').write_text(json.dumps({
                'protocol': 'fixture', 'viewportHeight': 900, 'dpr': 1,
                'fonts': {'fixture': 'frozen'}, 'captures': captures,
                'crossings': [{'sequence': i} for i in range(4)]}))

    def test_exact_group(self):
        self.assertEqual(MODULE.compare(self.reference, self.candidate)
                         ['matchedCaptures'], 64)

    def test_changed_trace_rejected(self):
        path = self.candidate / 'manifest.json'
        data = json.loads(path.read_text())
        data['crossings'][0]['sequence'] = 99
        path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, 'crossings'):
            MODULE.compare(self.reference, self.candidate)

    def test_tampered_image_rejected(self):
        (self.candidate / 'case-0.png').write_bytes(b'changed')
        with self.assertRaisesRegex(ValueError, 'PNG evidence'):
            MODULE.compare(self.reference, self.candidate)


if __name__ == '__main__':
    unittest.main()

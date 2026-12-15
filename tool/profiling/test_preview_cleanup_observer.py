import pathlib
import tempfile
import unittest
from qa_source_layout import CURRENT_EDITOR, CURRENT_EDITOR_STATE

import preview_cleanup_observer as observer


class CleanupObserverTest(unittest.TestCase):
    def test_current_production_checkout_is_refused(self):
        with self.assertRaisesRegex(ValueError, 'separate QA'):
            observer.install(observer.ROOT)

    def test_observation_preserves_call_order_and_does_not_add_cleanup_calls(self):
        original = (observer.ROOT / CURRENT_EDITOR_STATE).read_text()
        with tempfile.TemporaryDirectory() as directory:
            target = pathlib.Path(directory) / CURRENT_EDITOR_STATE
            target.parent.mkdir(parents=True)
            (pathlib.Path(directory) / CURRENT_EDITOR).write_bytes(
                (observer.ROOT / CURRENT_EDITOR).read_bytes())
            target.write_text(original)
            observer.install(directory)
            source = target.read_text()
            for call in ['audio.dispose()', 'startupAudio.dispose()', 'editor.close()', 'art.dispose()']:
                self.assertEqual(source.count(call), original.count(call))
            positions = [source.index("observe('" + name + "',")
                         for name in ['audio', 'startupAudio', 'drawing', 'editor', 'art']]
            self.assertEqual(positions, sorted(positions))
            self.assertIn('final sink = previewAuditCleanup;', source)
            with self.assertRaises(ValueError):
                observer.install(directory)

    def test_unknown_boundary_is_refused_without_modification(self):
        with tempfile.TemporaryDirectory() as directory:
            target = pathlib.Path(directory) / 'lib/presentation/editor_app.dart'
            target.parent.mkdir(parents=True)
            target.write_text('unrecognized source')
            with self.assertRaises(ValueError):
                observer.install(directory)
            self.assertEqual(target.read_text(), 'unrecognized source')

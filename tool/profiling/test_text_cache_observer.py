"""Keep cache measurement read-only and isolated from production."""
from pathlib import Path
import tempfile
import unittest
from qa_source_layout import CURRENT_EDITOR, CURRENT_EDITOR_STATE
import text_cache_observer as observer

class ObserverTests(unittest.TestCase):
    def test_rejects_production_and_duplicate_observation(self):
        with self.assertRaises(ValueError): observer.install(observer.ROOT)
        with tempfile.TemporaryDirectory(prefix='mbsketch-text-key-qa-') as tmp:
            root = Path(tmp)
            for f in ['lib/core/rendering/artwork.dart',CURRENT_EDITOR.as_posix(), CURRENT_EDITOR_STATE.as_posix()]:
                target = root / f; target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text((observer.ROOT / f).read_text())
            original = (root / 'lib/core/rendering/artwork.dart').read_text()
            observer.install(root)
            observed = (root / 'lib/core/rendering/artwork.dart').read_text()
            addition = observer.ADDITION.replace('ACTUAL_KEY', '_cacheKey')
            self.assertEqual(observed.replace(addition+'\n','',1),original)
            with self.assertRaises(ValueError): observer.install(root)

    def test_legacy_source_observes_actual_string_key(self):
        with tempfile.TemporaryDirectory(prefix='mbsketch-text-key-qa-') as tmp:
            root=Path(tmp)
            for f in ['lib/core/rendering/artwork.dart',CURRENT_EDITOR.as_posix(), CURRENT_EDITOR_STATE.as_posix()]:
                target=root/f;target.parent.mkdir(parents=True,exist_ok=True)
                text=(observer.ROOT/f).read_text()
                if f.endswith('artwork.dart'):text=text.replace('Object _cacheKey(Graphic g)', 'Object otherName(Graphic g)')
                target.write_text(text)
            observer.install(root)
            self.assertIn('auditTextCacheKey(Graphic g) => key(g)',(root/'lib/core/rendering/artwork.dart').read_text())

if __name__ == '__main__': unittest.main()

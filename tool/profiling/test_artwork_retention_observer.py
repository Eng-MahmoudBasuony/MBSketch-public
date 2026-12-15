"""Protect diagnostic isolation and exact restoration of production source."""
import pathlib
import tempfile
import unittest
from qa_source_layout import CURRENT_EDITOR, CURRENT_EDITOR_STATE
import artwork_retention_observer as observer

class ObserverSafetyTests(unittest.TestCase):
    def test_refuses_production_and_nested_checkout(self):
        for root in [observer.ROOT, observer.ROOT / 'artifacts/fake-qa']:
            with self.assertRaises(ValueError): observer.install(root)

    def test_census_is_insert_only_and_policy_source_is_restorable(self):
        with tempfile.TemporaryDirectory(prefix='mbsketch-retention-observer-') as folder:
            root = pathlib.Path(folder)
            files = ['lib/core/rendering/artwork.dart', 'lib/features/editor/domain/document/editor_cubit.dart', CURRENT_EDITOR.as_posix(), CURRENT_EDITOR_STATE.as_posix()]
            for relative in files:
                target = root / relative; target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text((observer.ROOT / relative).read_text())
            observer.install(root)
            for relative, insertion in [(files[0], observer.ARTWORK), (files[1], observer.EDITOR)]:
                observed = (root / relative).read_text()
                self.assertEqual(observed.replace(insertion + '\n', '', 1), (observer.ROOT / relative).read_text())
            for insertion in [observer.ARTWORK, observer.EDITOR]:
                self.assertNotIn('.clear()', insertion)
                self.assertNotIn('.dispose()', insertion)
                self.assertNotIn('.remove(', insertion)
            with self.assertRaises(ValueError): observer.install(root)

    def test_missing_boundary_rejected_without_inserting_census(self):
        with tempfile.TemporaryDirectory(prefix='mbsketch-retention-observer-') as folder:
            path = pathlib.Path(folder) / 'lib/core/rendering/artwork.dart'
            path.parent.mkdir(parents=True); path.write_text('unexpected source')
            with self.assertRaises(ValueError): observer.install(pathlib.Path(folder))
            self.assertEqual(path.read_text(), 'unexpected source')

if __name__ == '__main__': unittest.main()

"""Headless native QA preparation tests; no compilation, launch or input."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import uuid

ROOT = Path(__file__).resolve().parents[3]
MODULE = ROOT / 'tool/qa/prepare_focus_selection.py'
spec = importlib.util.spec_from_file_location('native_prep', MODULE)
prep = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prep)

class NativeResizePreparationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name)
        self.source = self.home / 'source'
        self.output = self.home / 'output'
        self.output.mkdir()
        self.delegate = self.source / 'macos/Runner/AppDelegate.swift'
        self.delegate.parent.mkdir(parents=True)
        self.original = (ROOT / 'macos/Runner/AppDelegate.swift').read_text()
        self.delegate.write_text(self.original)
        self.bundle = 'com.mbsketch.focusqa.focusResizeQa.r012345abcdef'
        self.container = self.home / 'Library/Containers' / self.bundle / 'Data'
        self.home_patch = patch.object(Path, 'home', return_value=self.home)
        self.home_patch.start()

    def tearDown(self):
        self.home_patch.stop()
        self.temp.cleanup()

    def test_existing_route_and_sender_preserve_dock_and_do_not_launch_or_focus(self):
        result = prep.prepare_resize_route(self.source, self.output, self.bundle, self.container)
        template = (ROOT / 'tool/profiling/text_focus_qa_app_delegate.swift.template').read_text()
        dock = self.original[self.original.index('enum MBSketchDockIcon {'):]
        self.assertEqual(self.delegate.read_text(), template.replace('__QA_ROUTE_ID__', result['routeID']) + '\n' + dock)
        self.assertEqual(str(uuid.UUID(result['routeID'])), result['routeID'])
        self.assertEqual(result['bundleIdentifier'], self.bundle)
        self.assertEqual(result['commandDirectory'], str(self.container / 'Library/Application Support/FocusResizeQA' / result['routeID']))
        self.assertEqual(Path(result['commandTool']).read_bytes(), (ROOT / 'tool/profiling/send_text_focus_resize_request.py').read_bytes())
        self.assertEqual(template.count('window.setContentSize('), 1)
        for forbidden in ('.activate(', 'makeKeyAndOrderFront(', 'makeFirstResponder(', 'requestFocus(', 'event.characters'):
            self.assertNotIn(forbidden, self.delegate.read_text())
        self.assertFalse(Path(result['commandDirectory']).exists())
        self.assertIn('actual native ready.json and width-observed remain required', result['resizeReadiness'])
        # This manifest can be consumed by the unchanged tested sender.
        json.dumps(result)

    def test_original_identity_and_wrong_container_are_rejected_before_writes(self):
        for bundle, container in [('com.mbsketch.app', self.container), (self.bundle, self.home / 'wrong')]:
            with self.assertRaises(ValueError):
                prep.prepare_resize_route(self.source, self.output, bundle, container)
            self.assertEqual(self.delegate.read_text(), self.original)
            self.assertEqual(list(self.output.iterdir()), [])

    def test_missing_shared_dock_helper_fails_without_mutation(self):
        self.delegate.write_text('import Cocoa\n')
        with self.assertRaisesRegex(ValueError, 'shared Dock'):
            prep.prepare_resize_route(self.source, self.output, self.bundle, self.container)
        self.assertEqual(self.delegate.read_text(), 'import Cocoa\n')
        self.assertEqual(list(self.output.iterdir()), [])

if __name__ == '__main__':
    unittest.main()

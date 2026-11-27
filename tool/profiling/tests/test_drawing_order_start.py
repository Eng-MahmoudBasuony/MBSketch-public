"""Headless BEGIN transport/identity tests; no SDK, native application or input."""
import importlib.util
import json
from pathlib import Path
import tempfile
import time
import unittest
from unittest.mock import patch

MODULE = Path(__file__).resolve().parents[1] / 'send_drawing_order_start.py'
spec = importlib.util.spec_from_file_location('begin', MODULE)
begin = importlib.util.module_from_spec(spec)
spec.loader.exec_module(begin)

class BeginTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.home = Path(self.temp.name)
        self.bundle_id = 'com.mbsketch.layerprofile.r012345abcdef'
        self.container = self.home / 'Library/Containers' / self.bundle_id / 'Data'
        self.support = self.container / 'Library/Application Support/test/run/support'
        self.support.mkdir(parents=True)
        self.bundle = self.home / 'Launch/LayerProfileQA.app'
        self.executable = str(self.bundle / 'Contents/MacOS/LayerProfileQA')
        self.manifest = self.home / 'prepared.json'
        self.m = {'bundleId': self.bundle_id, 'container': str(self.container),
                  'bundle': str(self.bundle), 'sourceCommit': 'a' * 40,
                  'startRoute': '01234567-89ab-4cde-8123-456789abcdef', 'startNonce': 'b' * 64}
        self.manifest.write_text(json.dumps(self.m))
        self.ready = self.support / 'profile-start-ready.json'
        self.r = {'bundleId': self.bundle_id, 'sourceCommit': 'a' * 40,
                  'routeId': self.m['startRoute'], 'nonce': self.m['startNonce'], 'pid': 123,
                  'epochUs': time.time_ns() // 1000, 'support': str(self.support),
                  'report': str(self.support / 'profile.jsonl'),
                  'beginPath': str(self.support / 'profile-begin.json'),
                  'consumedPath': str(self.support / 'profile-begin-consumed.json')}
        self.ready.write_text(json.dumps(self.r))
        self.home_patch = patch.object(Path, 'home', return_value=self.home)
        self.ps_patch = patch.object(begin.subprocess, 'check_output', return_value=self.executable)
        self.home_patch.start(); self.ps_patch.start()

    def tearDown(self):
        self.home_patch.stop(); self.ps_patch.stop(); self.temp.cleanup()

    def test_atomic_begin_exact_identity_and_no_second_request(self):
        payload = begin.send(self.manifest, self.ready)
        path = self.support / 'profile-begin.json'
        self.assertEqual(json.loads(path.read_text()), payload)
        self.assertEqual(payload['readyEpochUs'], self.r['epochUs'])
        self.assertFalse((self.support / 'profile-begin.new').exists())
        original = path.read_bytes()
        with self.assertRaisesRegex(ValueError, 'already submitted'):
            begin.send(self.manifest, self.ready)
        self.assertEqual(path.read_bytes(), original)

    def test_atomic_publish_sees_complete_json_and_never_overwrites_a_racer(self):
        original_link = begin.os.link
        observed = []
        def racing_link(temporary, request):
            observed.append(json.loads(Path(temporary).read_text()))
            Path(request).write_text('preserved-concurrent-request')
            original_link(temporary, request)
        with patch.object(begin.os, 'link', side_effect=racing_link):
            with self.assertRaises(FileExistsError): begin.send(self.manifest, self.ready)
        self.assertEqual(observed[0]['action'], 'BEGIN')
        self.assertEqual(observed[0]['nonce'], self.m['startNonce'])
        self.assertEqual((self.support / 'profile-begin.json').read_text(), 'preserved-concurrent-request')
        self.assertTrue((self.support / 'profile-begin.new').exists())

    def test_consumed_refuses_duplicate(self):
        (self.support / 'profile-begin-consumed.json').write_text('{}')
        with self.assertRaisesRegex(ValueError, 'already submitted'):
            begin.send(self.manifest, self.ready)

    def test_stale_future_nonce_source_and_pid_rejected(self):
        for key, value in [('epochUs', self.r['epochUs'] - 121_000_000),
                           ('epochUs', self.r['epochUs'] + 10_000_000),
                           ('nonce', 'c' * 64), ('sourceCommit', 'd' * 40), ('pid', False)]:
            row = {**self.r, key: value}; self.ready.write_text(json.dumps(row))
            with self.assertRaises(ValueError): begin.send(self.manifest, self.ready)
            self.assertFalse((self.support / 'profile-begin.json').exists())

    def test_actual_process_and_original_bundle_rejected(self):
        with patch.object(begin.subprocess, 'check_output', return_value='/Applications/MBSketch.app/Contents/MacOS/MBSketch'):
            with self.assertRaisesRegex(ValueError, 'prepared QA executable'):
                begin.send(self.manifest, self.ready)
        self.manifest.write_text(json.dumps({**self.m, 'bundleId': 'com.mbsketch.app'}))
        with self.assertRaisesRegex(ValueError, 'private Profile identity'):
            begin.send(self.manifest, self.ready)

    def test_ready_escape_symlink_and_path_mismatch_rejected(self):
        outside = self.home / 'profile-start-ready.json'; outside.write_text(json.dumps(self.r))
        with self.assertRaisesRegex(ValueError, 'escaped'): begin.send(self.manifest, outside)
        linked = self.support / 'linked'; linked.symlink_to(outside)
        with self.assertRaises(ValueError): begin.send(self.manifest, linked)
        self.ready.unlink(); self.ready.symlink_to(outside)
        with self.assertRaisesRegex(ValueError, 'readiness file'): begin.send(self.manifest, self.ready)
        self.ready.unlink()
        self.ready.write_text(json.dumps({**self.r, 'beginPath': str(self.home / 'request')}))
        with self.assertRaisesRegex(ValueError, 'Unexpected BEGIN path'):
            begin.send(self.manifest, self.ready)

    def test_waiting_template_orders_begin_before_stabilization_and_work(self):
        text = (MODULE.parent / 'drawing_order.dart.template').read_text()
        self.assertLess(text.index("emit('waiting-for-start'"), text.index("emit('start-accepted'"))
        self.assertLess(text.index("emit('start-accepted'"), text.index("emit('post-start-stabilized'"))
        self.assertLess(text.index("emit('post-start-stabilized'"), text.index("for (final input in"))
        self.assertIn('Duration(seconds:120)', text)
        self.assertIn('10_000_000', text)
        self.assertIn("begin['epochUs'] < readyEpochUs", text)
        self.assertIn('await beginFile.rename(consumedFile.path)', text)
        self.assertNotIn('requestFocus(', text)
        self.assertNotIn('.activate(', text)

if __name__ == '__main__': unittest.main()

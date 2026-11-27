"""Headless command transport tests; no AppKit window or QA process launch."""
import importlib.util,json,os,pathlib,tempfile,unittest
from unittest.mock import patch
MODULE=pathlib.Path(__file__).resolve().parents[1]/'send_text_focus_resize_request.py'
spec=importlib.util.spec_from_file_location('route',MODULE);route=importlib.util.module_from_spec(spec);spec.loader.exec_module(route)
class RouteTests(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.home=pathlib.Path(self.temp.name)
  self.directory=self.home/'Library/Containers/com.mbsketch.focusqa.focusResizeQa/Data/Library/Application Support/FocusResizeQA/test-route'
  self.directory.mkdir(parents=True)
  self.manifest=self.home/'manifest.json';self.manifest.write_text(json.dumps({'routeID':'test-route','commandDirectory':str(self.directory)}))
  (self.directory/'ready.json').write_text(json.dumps({'routeID':'test-route','directory':str(self.directory),'pid':os.getpid()}))
  self.home_patch=patch.object(pathlib.Path,'home',return_value=self.home);self.home_patch.start()
 def tearDown(self):self.home_patch.stop();self.temp.cleanup()
 def test_native_startup_boundary_has_no_unsupported_super(self):
  template=(MODULE.parent/'text_focus_qa_app_delegate.swift.template').read_text()
  self.assertNotIn('super.applicationDidFinishLaunching',template)
  self.assertNotIn('super.applicationWillTerminate',template)
  self.assertIn('FOCUS_QA_ROUTE_ENTER',template);self.assertIn('FOCUS_QA_ROUTE_READY',template)
  for token in ('addGlobalMonitor','keyEvent(','.activate(','makeFirstResponder(','requestFocus(', 'event.characters', 'event.charactersIgnoringModifiers'):
   self.assertNotIn(token,template)
  self.assertEqual(template.count('NSEvent.addLocalMonitorForEvents(matching: .keyDown)'),1)
  self.assertIn('keyCode == 48 || keyCode == 36 || keyCode == 49',template)
  self.assertIn('[weak self] event in',template)
  self.assertIn('return event',template)
  self.assertIn('NSEvent.removeMonitor(monitor)',template)
 def test_atomic_success_and_next_acknowledged_request(self):
  route.send(self.manifest,560)
  first=json.loads((self.directory/'request.json').read_text());self.assertEqual(first['sequence'],1)
  self.assertFalse((self.directory/'request.new').exists())
  (self.directory/'observations.jsonl').write_text(json.dumps({'sequence':1,'status':'width-observed'})+'\n')
  route.send(self.manifest,1360);self.assertEqual(json.loads((self.directory/'request.json').read_text())['sequence'],2)
 def test_unacknowledged_or_rejected_never_overwritten(self):
  route.send(self.manifest,560);prior=(self.directory/'request.json').read_bytes()
  with self.assertRaises(ValueError):route.send(self.manifest,1360)
  (self.directory/'observations.jsonl').write_text(json.dumps({'sequence':1,'status':'inactive-or-no-key-window'})+'\n')
  with self.assertRaises(ValueError):route.send(self.manifest,1360)
  self.assertEqual((self.directory/'request.json').read_bytes(),prior)
 def test_missing_ready_and_wrong_directory_rejected(self):
  (self.directory/'ready.json').unlink()
  with self.assertRaises(FileNotFoundError):route.send(self.manifest,560)
  self.manifest.write_text(json.dumps({'routeID':'test-route','commandDirectory':str(self.home)}))
  with self.assertRaises(ValueError):route.send(self.manifest,560)
 def test_unique_bundle_directory_and_ready_identity(self):
  bundle='com.mbsketch.focusqa.focusResizeQa.r012345abcdef'
  directory=self.home/'Library/Containers'/bundle/'Data/Library/Application Support/FocusResizeQA/01234567-89ab-4cde-8123-456789abcdef'
  directory.mkdir(parents=True)
  self.manifest.write_text(json.dumps({'bundleIdentifier':bundle,'routeID':'01234567-89ab-4cde-8123-456789abcdef','commandDirectory':str(directory)}))
  ready={'routeID':'01234567-89ab-4cde-8123-456789abcdef','directory':str(directory),'pid':os.getpid(),'bundleIdentifier':bundle}
  (directory/'ready.json').write_text(json.dumps(ready))
  route.send(self.manifest,560)
  self.assertTrue((directory/'request.json').exists())
  ready['bundleIdentifier']='com.mbsketch.app';(directory/'ready.json').write_text(json.dumps(ready))
  with self.assertRaisesRegex(ValueError,'Ready bundle mismatch'):route.send(self.manifest,1360)
 def test_new_manifest_non_uuid_routes_rejected_before_write(self):
  for bad in ('test-route','../escape','/tmp/escape'):
   self.manifest.write_text(json.dumps({'bundleIdentifier':'com.mbsketch.focusqa.focusResizeQa.r012345abcdef','routeID':bad,'commandDirectory':str(self.directory)}))
   with self.assertRaisesRegex(ValueError,'canonical QA route UUID'):route.send(self.manifest,560)
   self.assertFalse((self.directory/'request.json').exists())
 def test_original_bundle_rejected_even_with_matching_directory(self):
  self.manifest.write_text(json.dumps({'bundleIdentifier':'com.mbsketch.app','routeID':'test-route','commandDirectory':str(self.directory)}))
  with self.assertRaisesRegex(ValueError,'Unexpected QA bundle'):route.send(self.manifest,560)
 def test_preserved_height_policy_has_no_fixed_900_or_focus(self):
  template=(MODULE.parent/'text_focus_qa_app_delegate.swift.template').read_text()
  self.assertIn('height: before.height',template)
  self.assertIn('invalid-content-height',template)
  self.assertNotIn('height: 900',template)
  self.assertIn('preserve-current-content-height',template)
 def test_unsupported_width_no_request(self):
  with self.assertRaises(ValueError):route.send(self.manifest,900)
  self.assertFalse((self.directory/'request.json').exists())
if __name__=='__main__':unittest.main()

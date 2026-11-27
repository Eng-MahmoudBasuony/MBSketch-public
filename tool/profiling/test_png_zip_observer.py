import tempfile,unittest
from pathlib import Path
import png_zip_observer as observer
class ObserverTests(unittest.TestCase):
 def test_rejects_production(self):
  with self.assertRaises(ValueError):observer.install(observer.ROOT)
 def test_fails_closed(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'lib/infrastructure/export_service.dart';p.parent.mkdir(parents=True);p.write_text('unexpected')
   with self.assertRaises(ValueError):observer.install(d)
   self.assertEqual(p.read_text(),'unexpected')
 def test_observes_without_changing_policy(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'lib/infrastructure/export_service.dart';p.parent.mkdir(parents=True)
   original=(observer.ROOT/'lib/infrastructure/export_service.dart').read_text();p.write_text(original)
   observer.install(d);s=p.read_text()
   self.assertIn('256 * 1024 * 1024',s);self.assertIn('image.dispose();',s);self.assertIn('if (cancelled) throw ExportCancelled();',s)
   self.assertIn('final encoded = ZipEncoder().encode(archive);',s);self.assertIn('final result = Uint8List.fromList(encoded);',s)
   self.assertEqual(s[:s.index('  Future<Uint8List> pngSequence(')].split('  final cancellation')[1],original[:original.index('  Future<Uint8List> pngSequence(')].split('  final cancellation')[1])
   with self.assertRaises(ValueError):observer.install(d)
if __name__=='__main__':unittest.main()

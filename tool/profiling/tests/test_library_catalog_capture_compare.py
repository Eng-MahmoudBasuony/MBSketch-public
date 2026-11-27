"""Pure metadata comparison tests, no Flutter/native window."""
import json,pathlib,sys,tempfile,unittest,hashlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from compare_library_catalog_captures import compare
class CatalogCompareTests(unittest.TestCase):
 def fixture(self,path):
  path.mkdir();m={'protocol':'headless1','dpr':1,'fonts':['Inter','Tajawal'],'matrix':[560,1360],'captures':[{'name':'ar-dark-wide-saved','geometry':[0,0,280,300],'rgbaSha256':'same','pngSha256':'same','observations':{'filter':'qa'}}]};image=b'pure metadata fixture';(path/'ar-dark-wide-saved.png').write_bytes(image);m['captures'][0]['pngSha256']=hashlib.sha256(image).hexdigest();(path/'capture-manifest.json').write_text(json.dumps(m));return m
 def test_matched_and_different_raster(self):
  with tempfile.TemporaryDirectory()as tmp:
   root=pathlib.Path(tmp);self.fixture(root/'a');m=self.fixture(root/'b');self.assertEqual(compare(root/'a',root/'b')['status'],'matched')
   m['captures'][0]['rgbaSha256']='changed';(root/'b/capture-manifest.json').write_text(json.dumps(m));self.assertEqual(compare(root/'a',root/'b')['status'],'different')
 def test_crossing_state_difference_is_not_accepted(self):
  with tempfile.TemporaryDirectory()as tmp:
   root=pathlib.Path(tmp);self.fixture(root/'a');m=self.fixture(root/'b');m['crossings']=[{'phase':'narrow','hasFocus':False}];(root/'b/capture-manifest.json').write_text(json.dumps(m));result=compare(root/'a',root/'b');self.assertEqual(result['status'],'different');self.assertFalse(result['crossingsEqual'])
 def test_mismatched_protocol_rejected(self):
  with tempfile.TemporaryDirectory()as tmp:
   root=pathlib.Path(tmp);self.fixture(root/'a');m=self.fixture(root/'b');m['dpr']=2;(root/'b/capture-manifest.json').write_text(json.dumps(m))
   with self.assertRaises(ValueError):compare(root/'a',root/'b')
if __name__=='__main__':unittest.main()

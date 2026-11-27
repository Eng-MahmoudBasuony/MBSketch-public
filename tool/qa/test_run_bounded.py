import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from run_bounded import run

class BoundedCheckTests(unittest.TestCase):
    def invoke(self, code, seconds=3, rss=512, pressure=False):
        with tempfile.TemporaryDirectory(prefix='bounded-check-test-') as directory:
            root=Path(directory)
            status=run([sys.executable,'-c',code],root/'check.log',root/'result.json',seconds,rss,512,pressure)
            return status,json.loads((root/'result.json').read_text()),(root/'check.log').read_text()

    def test_success_retains_output_and_does_not_touch_preexisting_process(self):
        other=subprocess.Popen([sys.executable,'-c','import time;time.sleep(10)'])
        try:
            status,result,log=self.invoke('print("checked")')
            self.assertEqual(status,0)
            self.assertIn('checked',log)
            self.assertEqual(result['remainingOwnedPids'],[])
            self.assertIsNone(other.poll())
        finally:
            other.terminate();other.wait(timeout=2)

    def test_timeout_fails_and_cleans_owned_processes(self):
        status,result,_=self.invoke('import time;time.sleep(10)',seconds=.3)
        self.assertEqual(status,124)
        self.assertEqual(result['safetyStop'],'Wall-clock safety deadline')
        self.assertEqual(result['remainingOwnedPids'],[])

    def test_pressure_warning_stops_owned_worker(self):
        with patch('run_bounded.system_memory', side_effect=[{'pressureLevel':1}, {'pressureLevel':2}]):
            status,result,_=self.invoke('import time;time.sleep(10)',seconds=5,pressure=True)
        self.assertEqual(status,124)
        self.assertEqual(result['safetyStop'],'System memory-pressure safety limit')
        self.assertEqual(result['remainingOwnedPids'],[])

    def test_initial_pressure_prevents_starting_any_worker(self):
        with tempfile.TemporaryDirectory(prefix='bounded-pressure-test-') as folder:
            with patch('run_bounded.system_memory', return_value={'pressureLevel':2}), patch('run_bounded.processes') as inventory:
                with self.assertRaises(RuntimeError):
                    run([sys.executable,'-c','print("must not start")'],Path(folder)/'log',Path(folder)/'report',3,512,512,True)
                inventory.assert_not_called()

    def test_memory_limit_is_a_failed_check(self):
        status,result,_=self.invoke('import time;data=bytearray(16*1024*1024);time.sleep(10)',rss=1)
        self.assertEqual(status,124)
        self.assertEqual(result['safetyStop'],'RSS safety limit')
        self.assertEqual(result['remainingOwnedPids'],[])

if __name__=='__main__':unittest.main()

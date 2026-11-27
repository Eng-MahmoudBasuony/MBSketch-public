"""Actual worker process failure/cancellation contracts; no Flutter/native mocks."""
import argparse
import json
from pathlib import Path
import selectors
import subprocess
import tempfile
import unittest


class NativeWorkerContract(unittest.TestCase):
    worker = video = None

    def request(self, folder, **changes):
        request = {'video': str(self.video), 'target': [160, 593, 730, 35],
                   'viewport': [0, 85, 1182, 875]}
        request.update(changes)
        path = folder / 'request.json'
        path.write_text(json.dumps(request))
        return path

    def test_cancel_releases_real_process_and_hides_partial_result(self):
        with tempfile.TemporaryDirectory(prefix='video-worker-contract-') as directory:
            folder = Path(directory)
            result = folder / 'result.json'
            process = subprocess.Popen([str(self.worker), str(self.request(folder)), str(result)],
                                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            try:
                with selectors.DefaultSelector() as selector:
                    selector.register(process.stdout, selectors.EVENT_READ)
                    self.assertTrue(selector.select(timeout=10), 'Worker never started producing frames')
                    progress = json.loads(process.stdout.readline())
                    self.assertGreater(progress['frames'], 0)
                process.terminate()
                _, error = process.communicate(timeout=3)
                self.assertEqual(130, process.returncode, error)
                self.assertFalse(result.exists())
                self.assertEqual([], list(folder.glob('*.partial-*')))
            finally:
                if process.poll() is None:
                    process.kill()
                    process.communicate()
                process.stdout.close()
                process.stderr.close()

    def test_partial_analysis_preserves_source_pts(self):
        with tempfile.TemporaryDirectory(prefix='video-worker-contract-') as directory:
            folder = Path(directory)
            result = folder / 'result.json'
            process = subprocess.run([str(self.worker), str(self.request(folder, startUs=1_000_000, endUs=3_000_000)), str(result)],
                                     capture_output=True, text=True, timeout=10)
            self.assertEqual(0, process.returncode, process.stderr)
            samples = json.loads(result.read_text())['samples']
            self.assertGreater(len(samples), 0)
            self.assertTrue(all(1_000_000 <= sample['timeUs'] < 3_000_000 for sample in samples))
            self.assertTrue(all(a['timeUs'] < b['timeUs'] for a, b in zip(samples, samples[1:])))
            self.assertEqual([], list(folder.glob('*.partial-*')))

    def test_existing_result_is_never_overwritten(self):
        with tempfile.TemporaryDirectory(prefix='video-worker-contract-') as directory:
            folder = Path(directory)
            result = folder / 'result.json'
            result.write_bytes(b'preserved-result')
            process = subprocess.run([str(self.worker), str(self.request(folder)), str(result)],
                                     capture_output=True, text=True, timeout=10)
            self.assertNotEqual(0, process.returncode)
            self.assertEqual(b'preserved-result', result.read_bytes())
            self.assertEqual([], list(folder.glob('*.partial-*')))

    def test_invalid_region_and_missing_source_fail_without_result(self):
        with tempfile.TemporaryDirectory(prefix='video-worker-contract-') as directory:
            folder = Path(directory)
            for request in [{'target': [-1, 593, 730, 35]}, {'video': str(folder / 'missing.mov')}]:
                with self.subTest(request=request):
                    result = folder / 'result.json'
                    process = subprocess.run([str(self.worker), str(self.request(folder, **request)), str(result)],
                                             capture_output=True, text=True, timeout=10)
                    self.assertNotEqual(0, process.returncode)
                    self.assertFalse(result.exists())
                    self.assertEqual([], list(folder.glob('*.partial-*')))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--worker', type=Path, required=True)
    parser.add_argument('--video', type=Path, required=True)
    args = parser.parse_args()
    NativeWorkerContract.worker = args.worker.resolve(strict=True)
    NativeWorkerContract.video = args.video.resolve(strict=True)
    unittest.main(argv=['test_native_worker.py'])

"""Regression contracts for distribution cache identity and artifact integrity."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import bundle_native_tools as bundle


class NativeBundleContracts(unittest.TestCase):
    def package(self, directory):
        names = (*bundle.HELPERS, 'OpenCV-LICENSE', 'FLANN-LICENSE')
        for name in names:
            (directory / name).write_bytes(name.encode())
        manifest = {
            'opencvCommit': bundle.OPENCV_COMMIT,
            'artifactHashes': {name: hashlib.sha256((directory / name).read_bytes()).hexdigest()
                               for name in names},
        }
        (directory / 'provenance.json').write_text(json.dumps(manifest))
        return manifest

    def test_tracking_build_retains_required_modules_without_camera_sdk(self):
        options = dict(option[2:].split('=', 1) for option in bundle.OPENCV_OPTIONS)
        self.assertEqual(options['WITH_OBSENSOR'], 'OFF')
        self.assertTrue({'core', 'imgproc', 'video', 'calib3d', 'features2d', 'flann'}
                        .issubset(set(options['BUILD_LIST'].split(','))))
        self.assertEqual(options['WITH_AVFOUNDATION'], 'OFF')
        self.assertEqual(options['WITH_FFMPEG'], 'OFF')

    def test_every_helper_and_notice_is_verified_before_cache_reuse(self):
        with tempfile.TemporaryDirectory() as folder:
            directory = Path(folder)
            self.package(directory)
            self.assertTrue(bundle.verified_package(directory))
            (directory / 'FLANN-LICENSE').write_text('Changed notice')
            self.assertFalse(bundle.verified_package(directory))
            self.package(directory)
            (directory / bundle.HELPERS[-1]).unlink()
            self.assertFalse(bundle.verified_package(directory))

    def test_old_source_and_invalid_manifest_cannot_claim_valid_cache(self):
        with tempfile.TemporaryDirectory() as folder:
            directory = Path(folder)
            manifest = self.package(directory)
            manifest['opencvCommit'] = 'different-commit'
            (directory / 'provenance.json').write_text(json.dumps(manifest))
            self.assertFalse(bundle.verified_package(directory))
            (directory / 'provenance.json').write_text('{invalid')
            self.assertFalse(bundle.verified_package(directory))

    def test_source_sdk_architecture_and_options_invalidate_cache(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            native = root / 'tool/video_annotation/native'
            native.mkdir(parents=True)
            source = native / 'tracking.cpp'
            source.write_text('original source')
            for name in ('build_native_worker.py', 'bundle_native_tools.py'):
                (native.parent / name).write_text('builder')
            with patch.object(bundle, 'ROOT', root), \
                    patch.object(bundle.subprocess, 'check_output', return_value='26.0') as sdk, \
                    patch.object(bundle.platform, 'machine', return_value='arm64') as arch:
                original = bundle.source_key()
                self.assertEqual(bundle.source_key(), original)
                sdk.return_value = '27.0'
                self.assertNotEqual(bundle.source_key(), original)
                sdk.return_value = '26.0'
                arch.return_value = 'x86_64'
                self.assertNotEqual(bundle.source_key(), original)
                arch.return_value = 'arm64'
                source.write_text('changed source')
                self.assertNotEqual(bundle.source_key(), original)
                source.write_text('original source')
                with patch.object(bundle, 'OPENCV_OPTIONS', {'changed': True}):
                    self.assertNotEqual(bundle.source_key(), original)


if __name__ == '__main__':
    unittest.main()

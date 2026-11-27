"""Keep probe cleanup specific while tolerating macOS launch arguments."""
import re
import unittest
from pathlib import Path

from run_playback_probe import private_process_pattern


class ProbeProcessPatternTest(unittest.TestCase):
    def test_matches_only_fresh_private_executable_with_launch_arguments(self):
        app = Path('/tmp/private proof (15)/VideoTextureProof.app')
        executable = str(app / 'Contents/MacOS/MBSketch')
        pattern = private_process_pattern(app)
        self.assertIsNotNone(re.search(pattern, executable))
        self.assertIsNotNone(re.search(pattern, executable + ' -psn_0_123'))
        self.assertIsNone(re.search(pattern, '/Applications/MBSketch.app/Contents/MacOS/MBSketch'))
        self.assertIsNone(re.search(pattern, executable.replace('(15)', '(16)')))
        self.assertIsNone(re.search(pattern, executable.replace('.app', 'Xapp')))


if __name__ == '__main__':
    unittest.main()

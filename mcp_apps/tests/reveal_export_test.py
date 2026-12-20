"""Verify FileManager only receives files from a live, completed export."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'tool/mcp'))
import reveal_export
import file_manager


class FileManagerTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="MBSketch-")
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.transport = Mock()
        self.transport.discover.return_value = dict(access="full", visual=True)
        self.data = dict(proposalId="test", status="completed")
        self.transport.invoke.return_value = dict(structuredContent=self.data)
        self.args = dict(proposalId="test", file="video")
        for key, name in reveal_export.FILES.items():
            path = self.root / name
            path.touch()
            self.data[key] = str(path)
        patcher = patch("file_manager.subprocess.run")
        self.launch = patcher.start()
        self.addCleanup(patcher.stop)

    def test_selects_each_output_without_opening_it(self):
        for key in reveal_export.FILES:
            self.assertTrue(reveal_export.reveal(self.transport, dict(self.args, file=key)))
            self.assertEqual(self.launch.call_args[0][0], ["/usr/bin/open", "-R", self.data[key]])
            self.transport.invoke.assert_called_with(self.transport.discover.return_value,
                                                     "get_export_result", {"proposalId": "test"})

    def test_rejects_paths_and_missing_permissions(self):
        for args in (dict(self.args, path="/tmp"), dict(self.args, file="../video.mp4"), None):
            self.assertFalse(reveal_export.reveal(self.transport, args))
        for access, visual in (("ask", True), ("full", False)):
            self.transport.discover.return_value = dict(access=access, visual=visual)
            self.assertFalse(reveal_export.reveal(self.transport, self.args))
        self.transport.invoke.assert_not_called()
        self.launch.assert_not_called()

    def test_rejects_wrong_job_missing_file_and_symlink(self):
        for overrides in (dict(status="running"), dict(proposalId="other"), dict(video=self.data["script"])):
            with patch.dict(self.data, overrides):
                self.assertFalse(reveal_export.reveal(self.transport, self.args))
        path = Path(self.data["video"])
        path.unlink()
        self.assertFalse(reveal_export.reveal(self.transport, self.args))
        path.symlink_to(self.data["script"])
        self.assertFalse(reveal_export.reveal(self.transport, self.args))
        self.launch.assert_not_called()


class PlatformTest(unittest.TestCase):
    @patch.dict("os.environ", {"SystemRoot": "C:/Windows"})
    @patch("file_manager.subprocess.Popen")
    def test_explorer_selection(self, launch):
        file = "C:/Test Folder/ملف/video.mp4"
        self.assertTrue(file_manager.show(file, "win32"))
        self.assertEqual(launch.call_args[0][0], ["C:/Windows/explorer.exe", "/select,", file])

    @patch("file_manager._run")
    def test_linux_selection_and_directory_fallback(self, run):
        file = Path("/tmp/Test Folder/ملف/video.mp4")
        run.side_effect = [False, True]
        self.assertTrue(file_manager.show(file, "linux"))
        self.assertIn("['" + file.as_uri() + "']", run.call_args_list[0][0])
        run.assert_called_with("/usr/bin/xdg-open", str(file.parent))
        self.assertFalse(file_manager.show(file, "other"))


if __name__ == "__main__":
    unittest.main()

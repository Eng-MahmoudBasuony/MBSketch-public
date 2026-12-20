"""Exercise the real Codex config API in a disposable home."""
import hashlib
import io
import zipfile
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tool/mcp"))
import setup
from codex_revision import request, session
from installer_clients import CODEX_BINARIES, CodexClient


@unittest.skipUnless(any(os.access(p, os.X_OK) for p in CODEX_BINARIES), "Desktop required")
class CodexRevisionTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        env = patch.dict(os.environ, CODEX_HOME=temp.name)
        env.start()
        self.addCleanup(env.stop)
        self.config = self.home / "config.toml"
        self.adapter = self.home / "mbsketch/mbsketch.py"

    def test_legacy_registration_and_repeated_updates(self):
        client = CodexClient(self.home, "")
        client._run("add", "mbsketch", "--", "/usr/bin/python3", *client.args)
        with self.config.open("a") as out:
            out.write('tool_timeout_sec = 90\n[mcp_servers.mbsketch.env]\nOTHER = "keep"\n')
        original = self.config.read_bytes()
        self.assertEqual(setup.run("codex", b"first"), "update")
        self.assertEqual(self.config.read_bytes(), original)
        for payload in (b"first", b"second"):
            self.assertEqual(setup.run("codex", payload, True, True), "updated")
            config = self.config.read_text()
            self.assertIn(hashlib.sha256(payload).hexdigest(), config)
            self.assertIn('OTHER = "keep"', config)
            self.assertIn("tool_timeout_sec = 90", config)
            self.assertEqual(self.adapter.read_bytes(), payload)
            modified = self.config.stat().st_mtime_ns
            self.assertEqual(setup.run("codex", payload, True), "ready")
            self.assertEqual(self.config.stat().st_mtime_ns, modified)

    def test_gallery_after_reload_in_same_thread(self):
        bundle = setup.adapter_bytes()
        old = io.BytesIO()
        with zipfile.ZipFile(io.BytesIO(bundle)) as source, zipfile.ZipFile(old, "w") as target:
            self.assertIn("style-gallery.html", source.namelist(), "Run build_apps.sh first")
            for name in source.namelist():
                if name not in {"style-gallery.html", "quality-review.html"}:
                    target.writestr(name, source.read(name))
        self.assertEqual(setup.run("codex", old.getvalue(), True), "installed")
        binary = CodexClient(self.home, "").binary
        with session(binary, self.home, seconds=30) as process:
            self._verify_reload(process, bundle)

    def _verify_reload(self, process, bundle):
        request(process, 1, "initialize", {
            "clientInfo": {"name": "gallery_test", "version": "1"},
            "capabilities": {"experimentalApi": True},
        })
        request(process, None, "initialized", {})
        thread = request(process, 2, "thread/start", {"ephemeral": True})["thread"]["id"]

        def server(sequence):
            result = request(process, sequence, "mcpServerStatus/list", {
                "threadId": thread, "serverName": "mbsketch",
            })
            return next(entry for entry in result["data"] if entry["name"] == "mbsketch")

        gallery = "ui://mbsketch/style-gallery.html"
        export = "ui://mbsketch/export-dashboard.html"
        quality = "ui://mbsketch/quality-review.html"
        self.assertEqual([r["uri"] for r in server(3)["resources"]], [export])
        self.assertEqual(setup.run("codex", bundle, True, True), "updated")
        request(process, 4, "config/mcpServer/reload", None)
        updated = server(5)
        self.assertTrue({gallery, export, quality}.issubset(r["uri"] for r in updated["resources"]))
        self.assertEqual(updated["tools"]["get_quality_report"]["_meta"]["ui"]["resourceUri"], quality)
        self.assertEqual(updated["tools"]["get_edit_status"]["_meta"]["ui"]["resourceUri"], quality)
        tool = "list_drawing_styles"
        self.assertEqual(updated["tools"][tool]["_meta"]["ui"]["resourceUri"], gallery)
        result = request(process, 6, "mcpServer/tool/call", {
            "threadId": thread, "server": "mbsketch", "tool": tool, "arguments": {},
        })
        self.assertFalse(result.get("isError"))
        self.assertIn("neon", [s["styleId"] for s in result["structuredContent"]["styles"]])

    def test_failed_refresh_restores_previous_bundle(self):
        self.assertEqual(setup.run("codex", b"first", True), "installed")
        original = self.config.read_bytes()
        with patch("codex_revision.refresh", side_effect=OSError):
            self.assertEqual(setup.run("codex", b"second", True), "unavailable")
        self.assertEqual(self.config.read_bytes(), original)
        self.assertEqual(self.adapter.read_bytes(), b"first")


if __name__ == "__main__":
    unittest.main()

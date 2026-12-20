"""Exercise the packaged adapter offline, outside of the checkout."""
import json
from pathlib import Path
import os
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
MIME = "text/html;profile=mcp-app"


class BridgeTest(unittest.TestCase):
    def test_zipapp(self):
        with tempfile.TemporaryDirectory() as home:
            env = dict(os.environ, HOME=home, CODEX_HOME=home + "/.codex")
            setup = ROOT / "tool/mcp/setup.py"
            command = ["/usr/bin/python3", "-IB", str(setup), "cursor"]
            for expected in ("installed", "ready"):
                self.assertEqual(subprocess.check_output(command, cwd=home, env=env,
                                                         text=True).strip(), expected)
            adapter = Path(home) / "Library/Application Support/MBSketch MCP/cursor/mbsketch.py"
            for client, supported in (("cursor", False), ("cursor", True), ("codex", False), ("claude", True), ("claude", False)):
                linked_view = supported or client == "codex"
                caps = {"extensions": {"io.modelcontextprotocol/ui": {"mimeTypes": [MIME]}}}
                requests = [
                    ("initialize", {"capabilities": caps if supported else {}}),
                    ("tools/list", {}),
                    ("resources/list", {}),
                    ("resources/read", {"uri": "ui://mbsketch/export-dashboard.html"}),
                    ("resources/read", {"uri": "ui://mbsketch/style-gallery.html"}),
                    ("resources/read", {"uri": "ui://mbsketch/../tools.json"}),
                    ("resources/read", {"uri": []}),
                    ("resources/read", {"uri": "ui://mbsketch/quality-review.html"}),
                    ("ping", {}),
                    ("tools/call", {"name": "list_drawing_styles", "arguments": {}}),
                    ("tools/call", {"name": "list_drawing_styles", "arguments": {"path": "x"}}),
                ]
                lines = [json.dumps(dict(jsonrpc="2.0", id=i, method=m, params=p))
                         for i, (m, p) in enumerate(requests)]
                out = subprocess.check_output(["/usr/bin/python3", "-IB", str(adapter), client],
                                              input="\n".join(lines), cwd=home, env=env, text=True)
                init, tools, listing, read, gallery, invalid, malformed, review, ping, choices, extra = map(json.loads, out.splitlines())
                self.assertIn("resources", init["result"]["capabilities"])
                self.assertEqual("complete tool result" in init["result"]["instructions"], linked_view)
                linked = {t["name"]: t["_meta"]["ui"]["resourceUri"]
                          for t in tools["result"]["tools"] if "resourceUri" in t.get("_meta", {}).get("ui", {})}
                actions = [t for t in tools["result"]["tools"] if t["name"] == "reveal_export_file"]
                self.assertEqual(len(actions), int(linked_view))
                if actions:
                    self.assertEqual(actions[0]["_meta"]["ui"]["visibility"], ["app"])
                page, = read["result"]["contents"]
                styles, = gallery["result"]["contents"]
                views = {"export_video": page["uri"], "list_drawing_styles": styles["uri"]}
                quality, = review["result"]["contents"]
                views["get_quality_report"] = quality["uri"]
                self.assertEqual(quality["mimeType"], MIME)
                self.assertEqual(quality["text"], (ROOT / "mcp_apps/dist/quality-review.html").read_text())
                self.assertIn("verify_video_export", init["result"]["instructions"])
                self.assertEqual(styles["text"], (ROOT / "mcp_apps/dist/style-gallery.html").read_text())
                self.assertEqual(styles["mimeType"], MIME)
                self.assertEqual(page["mimeType"], MIME)
                self.assertCountEqual(views.values(), [r["uri"] for r in listing["result"]["resources"]])
                if client == "codex":
                    views["get_edit_status"] = quality["uri"]
                self.assertEqual(linked, views if linked_view else {})
                self.assertEqual(page["text"], (ROOT / "mcp_apps/dist/export-dashboard.html").read_text())
                self.assertEqual(page["_meta"]["ui"]["csp"]["connectDomains"], [])
                for error in (invalid, malformed):
                    self.assertEqual(error["error"]["code"], -32002)
                self.assertEqual(ping["result"], {})
                self.assertTrue(extra["result"]["isError"])
                if linked_view:
                    samples = choices["result"]["structuredContent"]["styles"]
                    self.assertEqual(samples[5]["styleId"], "neon")
                else:
                    self.assertTrue(choices["result"]["isError"])


if __name__ == "__main__":
    unittest.main()

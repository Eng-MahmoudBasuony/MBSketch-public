"""Local grant discovery and HTTP sessions for a single assistant."""
import http.client
import json
import os
from pathlib import Path
import re
import socket
import time

VERSION = "2025-11-25"
DIRECTORY = Path.home() / "Library/Containers/com.mbsketch.app/Data/tmp"


class EditorTransport:
    def __init__(self, client, directory=DIRECTORY):
        self.client = client
        self.directory = directory

    def discover(self):
        info = self.directory.stat()
        if info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise PermissionError()
        grants = []
        for path in self.directory.glob(f"mbs_{self.client}-*.sock"):
            if not path.is_socket() or path.is_symlink() or path.stat().st_uid != os.getuid():
                continue
            with socket.socket(socket.AF_UNIX) as peer:
                peer.settimeout(2)
                try:
                    peer.connect(str(path))
                except (ConnectionRefusedError, FileNotFoundError):
                    continue  # stale after a crash
                with peer.makefile("rb") as stream:
                    grant = json.loads(stream.readline(512))
                if not (0 < grant["port"] < 65536 and
                        re.fullmatch(r"[A-Za-z0-9_-]{43}=", grant["token"])):
                    raise ValueError()
                grants.append(grant)
        if len(grants) != 1:
            raise ConnectionError()
        return grants[0]

    def post(self, grant, message, session=None, *, retry=True):
        headers = {"Authorization": "Bearer " + grant["token"], "Content-Type": "application/json",
                   "Accept": "application/json, text/event-stream", "X-MBSketch-Client": f"{self.client}-stdio"}
        if session:
            headers.update({"Mcp-Session-Id": session, "MCP-Protocol-Version": VERSION})
        params = message.get("params", {})
        semantic = (params.get("name") == "sync_scene_narration"
                    and "semantic" in params.get("arguments", {}))
        visual = (params.get("name") == "trace_image"
                  and params.get("arguments", {}).get("separate") == "visual")
        narrated = (params.get("name") == "create_video" and "narration" in params.get("arguments", {}))
        review = params.get("name") in ("get_review_frames", "prepare_video_fixes", "verify_video_export")
        timeout = 105 if semantic or visual or narrated or review else 12
        conn = http.client.HTTPConnection("127.0.0.1", grant["port"], timeout=timeout)
        try:
            conn.request("POST", "/mcp", json.dumps(message), headers)
            response = conn.getresponse()
            # Only 429 is known to precede dispatch. Never replay an ambiguous edit.
            if response.status == 429 and retry:
                conn.close()
                time.sleep(1.05)
                return self.post(grant, message, session, retry=False)
            if response.status not in (200, 202):
                raise ConnectionError()
            body = response.read()
            return response.getheader("Mcp-Session-Id"), json.loads(body) if body else None
        finally:
            conn.close()

    def initialize(self, grant):
        session, reply = self.post(grant, dict(jsonrpc="2.0", id=1, method="initialize", params=dict(
            protocolVersion=VERSION, capabilities={}, clientInfo=dict(name=f"{self.client}-stdio", version="1"))))
        if not session or "result" not in reply:
            raise ConnectionError()
        self.post(grant, dict(jsonrpc="2.0", method="notifications/initialized"), session)
        return session

    def invoke(self, grant, name, arguments):
        result = self._invoke_once(grant, name, arguments)
        if name not in ("get_quality_report", "get_review_frames"):
            return result
        # A newly committed video can still be rebuilding its render plan.
        # Retry only explicit BUSY responses on the same document grant.
        for delay in (0.15, 0.35, 0.75):
            if not _editor_busy(result):
                break
            time.sleep(delay)
            result = self._invoke_once(grant, name, arguments)
        return result

    def _invoke_once(self, grant, name, arguments):
        session = self.initialize(grant)
        _, reply = self.post(grant, {
            "jsonrpc": "2.0", "id": 2, "method": "tools/call",
            "params": {"name": name, "arguments": arguments},
        }, session)
        return reply.get("result") if reply else None


def _editor_busy(result):
    if not isinstance(result, dict) or result.get("isError") is not True:
        return False
    content = result.get("content")
    if not isinstance(content, list) or len(content) != 1:
        return False
    item = content[0]
    return (isinstance(item, dict) and item.get("type") == "text"
            and str(item.get("text")).startswith("BUSY:"))

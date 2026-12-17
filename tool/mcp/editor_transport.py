"""Local grant discovery and HTTP sessions for a single assistant."""
import http.client
import json
import os
from pathlib import Path
import re
import socket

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

    def post(self, grant, message, session=None):
        headers = {"Authorization": "Bearer " + grant["token"], "Content-Type": "application/json",
                   "Accept": "application/json, text/event-stream", "X-MBSketch-Client": f"{self.client}-stdio"}
        if session:
            headers.update({"Mcp-Session-Id": session, "MCP-Protocol-Version": VERSION})
        conn = http.client.HTTPConnection("127.0.0.1", grant["port"], timeout=12)
        try:
            conn.request("POST", "/mcp", json.dumps(message), headers)
            response = conn.getresponse()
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
        session = self.initialize(grant)
        _, reply = self.post(grant, {
            "jsonrpc": "2.0", "id": 2, "method": "tools/call",
            "params": {"name": name, "arguments": arguments},
        }, session)
        return reply.get("result")

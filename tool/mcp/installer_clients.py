"""Client-specific registration. Inspection never installs a bridge."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

import codex_revision

CODEX_BINARIES = (
    "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
    "/Applications/Codex.app/Contents/Resources/codex",
)
CONFIGS = {
    "claude": "Library/Application Support/Claude/claude_desktop_config.json",
    "cursor": ".cursor/mcp.json",
}


class Conflict(Exception):
    """An existing configuration cannot be safely managed by this installer."""


def read_file(path):
    if path.is_symlink():
        raise Conflict()
    return path.read_bytes() if path.exists() else None


def replace_file(path, data, original):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        temporary = Path(temp.name)
        try:
            temp.write(data)
            temp.close()
            if read_file(path) != original:
                raise Conflict()
            os.replace(temporary, path)
        finally:
            temporary.unlink(missing_ok=True)


class JsonClient:
    needs_refresh = False

    def __init__(self, home, name):
        self.path = home / CONFIGS[name]
        self.root = home / "Library/Application Support/MBSketch MCP" / name
        args = ["-I", str(self.root / "mbsketch.py"), name]
        self.entry = {"command": "/usr/bin/python3", "args": args}

    def registered(self):
        self.original = read_file(self.path)
        self.config = json.loads(self.original) if self.original is not None else {}
        if not isinstance(self.config, dict):
            raise Conflict()
        servers = self.config.setdefault("mcpServers", {})
        if not isinstance(servers, dict):
            raise Conflict()
        if "mbsketch" not in servers:
            return False
        if servers["mbsketch"] != self.entry:
            raise Conflict()
        return True

    def register(self):
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.config["mcpServers"]["mbsketch"] = self.entry
        data = json.dumps(self.config, indent=2, ensure_ascii=False) + "\n"
        replace_file(self.path, data.encode(), self.original)


class CodexClient:
    def __init__(self, home, revision):
        self.revision = revision
        self.needs_refresh = False
        self.home = home
        self.root = home / "mbsketch"
        self.args = ["-I", str(self.root / "mbsketch.py")]
        self.binary = next((p for p in CODEX_BINARIES if os.access(p, os.X_OK)), None)
        if not self.binary:
            raise FileNotFoundError()

    def _run(self, *args):
        return subprocess.check_output(
            [self.binary, "mcp", *args], cwd=self.home, timeout=15,
            stderr=subprocess.DEVNULL, env={**os.environ, "CODEX_HOME": str(self.home)},
        )

    def registered(self):
        if not self.home.exists():
            return False
        servers = json.loads(self._run("list", "--json"))
        existing = next((s for s in servers if s["name"] == "mbsketch"), None)
        if existing is None:
            return False
        transport = existing["transport"]
        if (not existing["enabled"] or transport.get("command") != "/usr/bin/python3"
                or transport.get("args") != self.args):
            raise Conflict()
        env = transport.get("env") or {}
        self.needs_refresh = env.get(codex_revision.KEY) != self.revision
        return True

    def register(self):
        if self.needs_refresh:
            codex_revision.refresh(self.binary, self.home, self.args, self.revision)
            return
        self._run("add", "mbsketch", "--env", f"{codex_revision.KEY}={self.revision}",
                  "--", "/usr/bin/python3", *self.args)


def client_for(name, revision):
    if name == "codex":
        return CodexClient(Path(os.environ.get("CODEX_HOME", Path.home() / ".codex")), revision)
    return JsonClient(Path.home(), name)

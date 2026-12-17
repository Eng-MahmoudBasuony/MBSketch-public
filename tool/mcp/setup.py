"""Install the local stdio bridge for a selected desktop client."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import sys


def install(home, binary):
    def codex(*args):
        return subprocess.check_output([binary, "mcp", *args], cwd=home, text=True,
                                       stderr=subprocess.DEVNULL, timeout=15)

    root = home / "mbsketch"
    if root.is_symlink():
        raise ValueError("Unexpected installation directory")
    target = root / "mbsketch.py"
    args = ["-I", str(target)]
    servers = json.loads(codex("list", "--json"))
    existing = next((s for s in servers if s["name"] == "mbsketch"), None)
    if existing:
        transport = existing["transport"]
        if (not existing["enabled"] or transport.get("command") != "/usr/bin/python3"
                or transport.get("args") != args):
            raise ValueError("Another mbsketch entry exists")
    root.mkdir(mode=0o700, exist_ok=True)
    content = Path(__file__).with_name("mbsketch.py").read_bytes()
    if target.is_symlink() or (not existing and target.exists() and target.read_bytes() != content):
        raise ValueError("Unexpected installation file")
    with tempfile.NamedTemporaryFile(dir=root, delete=False) as temp:
        temp.write(content)
    os.replace(temp.name, target)
    if not existing:
        codex("add", "mbsketch", "--", "/usr/bin/python3", *args)


def install_json(home, client):
    relative = {"claude": "Library/Application Support/Claude/claude_desktop_config.json",
                "cursor": ".cursor/mcp.json"}[client]
    path = home / relative
    if path.is_symlink():
        raise ValueError("Refusing to replace a linked config")
    original = path.read_bytes() if path.exists() else None
    config = json.loads(original) if original is not None else {}
    servers = config.setdefault("mcpServers", {})
    root = home / "Library/Application Support/MBSketch MCP" / client
    target = root / "mbsketch.py"
    entry = {"command": "/usr/bin/python3", "args": ["-I", str(target), client]}
    if "mbsketch" in servers and servers["mbsketch"] != entry:
        raise ValueError("Conflicting mbsketch entry")
    if root.is_symlink() or target.is_symlink():
        raise ValueError("Unexpected adapter location")
    root.mkdir(parents=True, mode=0o700, exist_ok=True)
    path.parent.mkdir(parents=True, exist_ok=True)
    content = Path(__file__).with_name("mbsketch.py").read_bytes()
    if target.exists() and "mbsketch" not in servers and target.read_bytes() != content:
        raise ValueError("Unrecognized adapter")
    with tempfile.NamedTemporaryFile(dir=root, delete=False) as temp:
        temp.write(content)
    os.replace(temp.name, target)
    if "mbsketch" in servers:
        return
    servers["mbsketch"] = entry
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        temp.write((json.dumps(config, indent=2, ensure_ascii=False) + "\n").encode())
    if (path.read_bytes() if path.exists() else None) != original:
        os.unlink(temp.name)
        raise ValueError("Config changed during setup")
    os.replace(temp.name, path)


if __name__ == "__main__":
    if sys.argv[1:] and sys.argv[1:] != ["codex"]:
        install_json(Path.home(), sys.argv[1])
        sys.exit(0)
    candidates = ["/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
                  "/Applications/Codex.app/Contents/Resources/codex"]
    binary = next(path for path in candidates if os.access(path, os.X_OK))
    home = Path(os.environ.get("CODEX_HOME", Path.home() / ".codex"))
    home.mkdir(mode=0o700, exist_ok=True)
    install(home, binary)

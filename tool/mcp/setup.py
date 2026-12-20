"""Inspect, install or update the selected assistant's local MCP bridge."""
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import zipfile

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from installer_clients import CONFIGS, Conflict, client_for, read_file, replace_file


def adapter_bytes():
    """Stable archive bytes make a repeated install a no-op."""
    bundle = io.BytesIO()
    with zipfile.ZipFile(bundle, "w") as archive:
        sources = ["mbsketch.py", "editor_transport.py", "resource_registry.py", "file_manager.py", "reveal_export.py", "tools.json"]
        catalog = json.loads(Path(__file__).with_name("tools.json").read_text())
        for entry in catalog:
            if "ui" in entry:
                page = entry["ui"]["resourceUri"].rsplit("/", 1)[-1]
                if Path(__file__).with_name(page).is_file() and page not in sources:
                    sources.append(page)
        for source in sources:
            target = "__main__.py" if source == "mbsketch.py" else source
            archive.writestr(zipfile.ZipInfo(target), Path(__file__).with_name(source).read_bytes())
    return bundle.getvalue()


def configure(client, bundle, apply, update_only):
    if client.root.is_symlink():
        raise Conflict()
    target = client.root / "mbsketch.py"
    previous = read_file(target)
    registered = client.registered()
    if update_only and not registered:
        raise Conflict()
    if not registered and previous not in (None, bundle):
        raise Conflict()
    if registered and previous == bundle and not client.needs_refresh:
        return "ready"
    action = "update" if registered else "install"
    if not apply:
        return action
    client.root.mkdir(parents=True, mode=0o700, exist_ok=True)
    if previous != bundle:
        replace_file(target, bundle, previous)
    if not registered or client.needs_refresh:
        try:
            client.register()
        except Exception:
            if previous is None and read_file(target) == bundle:
                target.unlink()
            elif previous is not None and previous != bundle:
                replace_file(target, previous, bundle)
            raise
    return "updated" if registered else "installed"


def run(name, bundle, apply=False, update_only=False):
    try:
        return configure(client_for(name, hashlib.sha256(bundle).hexdigest()), bundle, apply, update_only)
    except (Conflict, ValueError, KeyError, TypeError):
        return "conflict"
    except (subprocess.SubprocessError, OSError):
        return "unavailable"


if __name__ == "__main__":
    clients = ("codex", *CONFIGS)
    args = sys.argv[1:] or ["codex"]
    package = adapter_bytes()
    name = args[0].removeprefix("--update-")
    if args == ["--status"]:
        print(json.dumps({name: run(name, package) for name in clients}))
    elif len(args) == 1 and name in clients:
        result = run(name, package, apply=True, update_only=name != args[0])
        print(result)
        sys.exit(0 if result in ("ready", "updated", "installed") else 1)
    else:
        sys.exit("Unsupported client")

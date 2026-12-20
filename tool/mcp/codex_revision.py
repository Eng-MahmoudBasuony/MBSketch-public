"""Refresh only the MBSketch launch signature using Codex's config API."""
from contextlib import contextmanager
import json
import os
import subprocess
from threading import Timer

KEY = "MBSKETCH_BUNDLE_SHA256"


def request(process, sequence, method, params):
    message = {"method": method, "params": params}
    if sequence:
        message["id"] = sequence
    process.stdin.write(json.dumps(message) + "\n")
    process.stdin.flush()
    if not sequence:
        return
    for line in process.stdout:
        reply = json.loads(line)
        if reply.get("id") == sequence and "method" not in reply:
            if "error" in reply:
                raise ValueError("Codex rejected the configuration update")
            return reply["result"]
    raise OSError("Codex closed the configuration session")


def _update(process, path, args, revision):
    request(process, 1, "initialize", {
        "clientInfo": {"name": "mbsketch_setup", "version": "1"},
    })
    request(process, None, "initialized", {})
    config = request(process, 2, "config/read", {"includeLayers": True})
    user = next((layer for layer in config["layers"]
                 if layer["name"].get("type") == "user"
                 and layer["name"].get("file") == str(path.resolve())), None)
    if not user or not user.get("version") or path.is_symlink():
        raise ValueError("Missing user configuration")
    entry = user["config"]["mcp_servers"]["mbsketch"]
    if entry.get("command") != "/usr/bin/python3" or entry.get("args") != args:
        raise ValueError("Unexpected registration")
    result = request(process, 3, "config/value/write", {
        "expectedVersion": user["version"],
        "keyPath": f"mcp_servers.mbsketch.env.{KEY}",
        "value": revision,
        "mergeStrategy": "replace",
    })
    if result["status"] != "ok":
        raise ValueError("Unexpected config status")


@contextmanager
def session(binary, home, seconds=15):
    with subprocess.Popen(
        [binary, "app-server"], cwd=home,
        env={**os.environ, "CODEX_HOME": str(home)},
        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL, text=True,
    ) as process:
        timeout = Timer(seconds, process.kill)
        timeout.start()
        try:
            yield process
        finally:
            process.terminate()
            process.wait()
            timeout.cancel()


def refresh(binary, home, args, revision):
    with session(binary, home) as process:
        _update(process, home / "config.toml", args, revision)

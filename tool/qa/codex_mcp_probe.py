"""Exercise a running MBSketch server via Codex Desktop or CLI.

Pass the local port as the first argument and the token on stdin. Starts no
model turn. Uses a disposable home unless --registered is requested.
"""
import argparse
import base64
import json
from pathlib import Path
import struct
import time
import os
import re
import signal
import subprocess
import sys
import tempfile


def probe(process, options):
    def send(method, params, request_id=None):
        message = dict(method=method, params=params)
        if request_id is not None:
            message["id"] = request_id
        process.stdin.write(json.dumps(message) + "\n")
        process.stdin.flush()
        if request_id is None:
            return
        for line in process.stdout:
            reply = json.loads(line)
            if reply.get("id") != request_id or "method" in reply:
                continue
            if "error" in reply:
                raise RuntimeError(f"{method} failed ({reply['error']['code']})")
            return reply["result"]
        raise RuntimeError(f"Codex disconnected during {method}")

    send("initialize", {
        "clientInfo": {"name": "mbsketch_probe", "version": "1.0"},
        "capabilities": {"experimentalApi": True, "requestAttestation": False},
    }, 1)
    send("initialized", {})
    thread = send("thread/start", {"ephemeral": True}, 2)["thread"]["id"]
    catalog = send("mcpServerStatus/list", {
        "threadId": thread, "serverName": "mbsketch",
    }, 3)["data"]
    required = {"get_editor_context"}
    if options.frames:
        required.update(("get_scene", "render_frame"))
    if len(catalog) != 1 or not required.issubset(catalog[0]["tools"]):
        raise RuntimeError("Missing tools. Check the port and visual grant in MBSketch.")
    print("Codex discovered", ", ".join(sorted(catalog[0]["tools"])), flush=True)
    sequence = 3
    window = time.monotonic()

    def call(name, **arguments):
        nonlocal sequence, window
        # Leave room for initialization and discovery in the server rate limit.
        if sequence > 3 and (sequence - 3) % 20 == 0:
            time.sleep(max(0, 1.1 - (time.monotonic() - window)))
            window = time.monotonic()
        sequence += 1
        result = send("mcpServer/tool/call", {
            "threadId": thread, "server": "mbsketch",
            "tool": name, "arguments": arguments,
        }, sequence)
        if result.get("isError"):
            raise RuntimeError(f"{name} failed. Refresh the selection or check project timing.")
        return result

    data = call("get_editor_context")["structuredContent"]
    summary = {key: data[key] for key in (
        "revision", "sceneCount", "activeSceneNumber", "selectedGraphicIds",
        "durationSeconds", "canvasWidth", "canvasHeight",
    )}
    if options.drawing:
        tool, graphic, payload = options.drawing
        arguments = json.loads(payload)
        if tool not in {"get_drawing_style","get_strokes","validate_drawing","preview_drawing",
                        "set_drawing_style","set_pen_style","set_hand_style","reorder_strokes",
                        "reverse_stroke","optimize_strokes"}:
            raise ValueError("Unknown drawing tool")
        result = call(tool, snapshotId=data["snapshotId"], graphicId=graphic, **arguments)
        summary["drawing"] = result["structuredContent"]
        if tool == "preview_drawing":
            image, = [item for item in result["content"] if item["type"] == "image"]
            png = base64.b64decode(image["data"], validate=True)
            target = Path(tempfile.mkdtemp(prefix="mbsketch-", dir=options.output)) / "drawing.png"
            target.write_bytes(png)
            summary["preview"] = str(target)
    if options.edit:
        graphic, seconds = options.edit
        summary["edit"] = call("set_graphic_duration", snapshotId=data["snapshotId"],
                               graphicId=graphic, durationSeconds=float(seconds))["structuredContent"]
    if options.status:
        summary["edit"] = call("get_edit_status", proposalId=options.status)["structuredContent"]
    if options.frames:
        target = Path(tempfile.mkdtemp(prefix="mbsketch-", dir=options.output))
        context = {"snapshotId": data["snapshotId"]}
        scene = call("get_scene", **context, sceneId=data["activeSceneId"])["structuredContent"]
        while "nextCursor" in scene:
            page = call("get_scene", **context, sceneId=data["activeSceneId"],
                        cursor=scene.pop("nextCursor"))["structuredContent"]
            for field in ("graphics", "cameras", "audio"):
                scene[field].extend(page[field])
        (target / "scene.json").write_text(json.dumps(scene, ensure_ascii=False, indent=2))
        summary.update(directory=str(target), graphicCount=scene["graphicCount"], frames=[])
        for index, seconds in enumerate(options.frames):
            start = time.monotonic()
            frame = call("render_frame", **context, timeSeconds=seconds, maxEdgePx=options.edge)
            image, = [item for item in frame["content"] if item["type"] == "image"]
            png = base64.b64decode(image["data"], validate=True)
            info = frame["structuredContent"]
            if (image["mimeType"] != "image/png" or not png.startswith(b"\x89PNG\r\n\x1a\n")
                    or struct.unpack(">II", png[16:24]) != (info["width"], info["height"])
                    or info["timeSeconds"] != seconds or info["snapshotId"] != context["snapshotId"]):
                raise RuntimeError("Unexpected image response")
            filename = f"frame-{index:02d}.png"
            (target / filename).write_bytes(png)
            summary["frames"].append(dict(file=filename, seconds=seconds, bytes=len(png),
                                          elapsedMs=round((time.monotonic()-start)*1000)))
    print(json.dumps(summary))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", type=int, nargs="?")
    parser.add_argument("--registered", action="store_true",
                        help="Use the installed mbsketch adapter and current Codex settings")
    parser.add_argument("--desktop", action="store_true", help="Use the macOS Desktop bundled app-server")
    parser.add_argument("--frames", type=float, nargs="+", help="Project times in seconds")
    parser.add_argument("--output", type=Path, help="Parent for a private results directory")
    parser.add_argument("--edge", type=int, default=960)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--drawing", nargs=3, metavar=("TOOL", "GRAPHIC_ID", "ARGS_JSON"))
    action.add_argument("--edit", nargs=2, metavar=("GRAPHIC_ID", "SECONDS"))
    action.add_argument("--status", help="Check the last proposal ID")
    options = parser.parse_args()
    if (options.edit or options.drawing) and options.frames:
        parser.error("editing needs a separate inspection call")
    if options.registered and options.port is not None:
        parser.error("omit port for registered adapter")
    port = options.port
    token = "" if options.registered else sys.stdin.read().strip()
    if not options.registered and (not port or not 0 < port < 65536 or not re.fullmatch(r"[A-Za-z0-9_-]{43}=", token)):
        raise ValueError("Expected the MBSketch port and a fresh token on stdin")
    binary = "codex"
    if options.desktop:
        candidates = (
            "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
            "/Applications/Codex.app/Contents/Resources/codex",
        )
        binary = next((path for path in candidates if os.access(path, os.X_OK)), None)
        if not binary:
            raise RuntimeError("Codex Desktop executable unavailable")
    config = (f'mcp_servers.mbsketch={{url="http://127.0.0.1:{port}/mcp",'
              'bearer_token_env_var="MBSKETCH_TOKEN"}')
    with tempfile.TemporaryDirectory() as home:
        with subprocess.Popen(
            [binary, "app-server"] if options.registered else [binary, "-c", config, "app-server"], cwd=home,
            env=None if options.registered else {**os.environ, "CODEX_HOME": home, "MBSKETCH_TOKEN": token},
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            text=True,
        ) as process:
            try:
                signal.signal(signal.SIGALRM, timeout)
                signal.alarm(45)
                probe(process, options)
            finally:
                signal.alarm(0)
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()


def timeout(*_):
    raise TimeoutError("Codex probe timed out")


if __name__ == "__main__":
    main()

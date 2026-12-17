"""Desktop stdio adapter. No clipboard, stored credential or editor at startup."""
import http.client
import json
from pathlib import Path
import sys

# Isolated Python ignores the script directory. An installed zipapp supplies it.
sys.dont_write_bytecode = True
if __package__ is None:
    sys.path.insert(0, str(Path(__file__).resolve().parent))
from editor_transport import EditorTransport, VERSION


# The same loader reads the source tree and the installed single-file zipapp.
def load_catalog():
    path = Path(__file__).with_name("tools.json")
    entries = json.loads(__loader__.get_data(str(path)))
    tools = [entry["tool"] for entry in entries]
    access = {entry["tool"]["name"]: entry["access"] for entry in entries}
    if not tools or len(access) != len(tools) or not set(access.values()) <= {"metadata", "visual", "edit"}:
        raise ValueError("Invalid MBSketch tool catalog")
    return tools, access


TOOLS, ACCESS = load_catalog()


def error(text):
    return dict(isError=True, content=[dict(type="text", text=text)])


def call(transport, params):
    name = params["name"]
    if name not in ACCESS:
        return error("Unknown MBSketch tool.")
    grant = transport.discover()
    if ACCESS[name] == "edit" and grant.get("access") not in ("ask", "full"):
        return error("READ_ONLY: choose Ask before editing or Full access inside MBSketch.")
    if ACCESS[name] != "metadata" and not grant["visual"]:
        return error("Reconnect in MBSketch with Scenes & frames permission.")
    result = transport.invoke(grant, name, params.get("arguments", {}))
    return result or error("MBSketch rejected the call. Check the arguments.")


def main(transport):
    for line in sys.stdin:
        try:
            message = json.loads(line)
        except ValueError:
            continue
        if not isinstance(message, dict) or "id" not in message:
            continue
        reply = dict(jsonrpc="2.0", id=message["id"])
        method = message.get("method")
        if method == "initialize":
            params = message.get("params")
            version = params.get("protocolVersion") if isinstance(params, dict) else None
            reply["result"] = dict(protocolVersion=version if version in (
                "2024-11-05", "2025-03-26", "2025-06-18", VERSION) else VERSION,
                capabilities=dict(tools={}), serverInfo=dict(name="MBSketch", version="1.0"))
        elif method == "ping":
            reply["result"] = {}
        elif method == "tools/list":
            reply["result"] = dict(tools=TOOLS)
        elif method == "tools/call":
            try:
                reply["result"] = call(transport, message["params"])
            except (OSError, ValueError, TypeError, KeyError, http.client.HTTPException):
                reply["result"] = error(f"Open one project in MBSketch, choose Tools → MCP server, select {transport.client.title()} and connect.")
        else:
            reply["error"] = dict(code=-32601, message="Method not found")
        print(json.dumps(reply, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    client = sys.argv[1] if len(sys.argv) == 2 else "codex"
    if len(sys.argv) > 2 or client not in ("claude", "cursor", "codex"):
        raise SystemExit("Unsupported client")
    main(EditorTransport(client))

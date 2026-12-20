"""Desktop dashboard action. Only the editor can supply a destination."""
from pathlib import Path
import file_manager

FILES = {"video": "video.mp4", "project": "project.mbsketch", "script": "script.txt"}
TOOL = {
    "name": "reveal_export_file",
    "description": "Reveal one completed export file in the file manager after a user click.",
    "inputSchema": {
        "type": "object",
        "properties": {
            "proposalId": {"type": "string", "minLength": 1},
            "file": {"type": "string", "enum": list(FILES)},
        },
        "required": ["proposalId", "file"],
        "additionalProperties": False,
    },
    "_meta": {"ui": {"visibility": ["app"]}},
    "annotations": {"readOnlyHint": False, "destructiveHint": False, "openWorldHint": False},
}


def reveal(transport, args):
    if not isinstance(args, dict) or set(args) != {"proposalId", "file"}:
        return False
    proposal, file = args["proposalId"], args["file"]
    if not isinstance(proposal, str) or not proposal or not isinstance(file, str) or file not in FILES:
        return False
    grant = transport.discover()
    if grant.get("access") != "full" or not grant.get("visual"):
        return False
    reply = transport.invoke(grant, "get_export_result", {"proposalId": proposal})
    if not reply or reply.get("isError"):
        return False
    data = reply.get("structuredContent") or {}
    if data.get("proposalId") != proposal or data.get("status") != "completed":
        return False
    raw = data.get(file)
    if not isinstance(raw, str):
        return False
    path = Path(raw)
    if not path.is_absolute() or path.name != FILES[file] or not path.parent.name.startswith("MBSketch-"):
        return False
    if ".." in path.parts or path.parent.is_symlink() or path.is_symlink() or not path.is_file():
        return False
    return file_manager.show(path)

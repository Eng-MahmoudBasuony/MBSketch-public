"""Offline, allow-listed MCP Apps resources in the desktop adapter."""
import http.client
from pathlib import Path

MIME = "text/html;profile=mcp-app"
EXTENSION = "io.modelcontextprotocol/ui"


def supports_apps(params, client):
    info = params.get("clientInfo") if isinstance(params, dict) else None
    name = str(info.get("name", "")).lower() if isinstance(info, dict) else ""
    if client == "codex" or (client in ("claude", "cursor") and client in name):
        return True
    current = params
    for key in ("capabilities", "extensions", EXTENSION, "mimeTypes"):
        current = current.get(key) if isinstance(current, dict) else None
    return isinstance(current, list) and MIME in current


class Resources:
    def __init__(self, entries):
        self.gallery = None
        self.views = {}
        self.pages = {}
        for entry in entries:
            if "ui" not in entry:
                continue
            uri = entry["ui"]["resourceUri"]
            file = Path(__file__).with_name(uri.rsplit("/", 1)[-1])
            try:
                page = __loader__.get_data(str(file)).decode("utf8")
            except OSError:
                continue  # Source checkout without the optional frontend build.
            self.views[entry["tool"]["name"]] = entry["ui"]
            self.pages[uri] = page
            if entry["tool"]["name"] == "list_drawing_styles":
                self.gallery = entry.get("publicGallery")

    def describe(self, tool, client=None):
        view = self.views.get(tool["name"])
        if client == "codex" and tool["name"] == "get_edit_status":
            view = self.views.get("get_quality_report")
        if not view:
            return tool
        return {**tool, "_meta": {**tool.get("_meta", {}), "ui": view}}

    def listing(self):
        return [dict(uri=uri, name=uri.rsplit("/", 1)[-1], mimeType=MIME)
                for uri in self.pages]

    def read(self, params):
        uri = params.get("uri") if isinstance(params, dict) else None
        if not isinstance(uri, str) or uri not in self.pages:
            return None
        policy = dict(connectDomains=[], resourceDomains=[])
        return dict(uri=uri, mimeType=MIME, text=self.pages[uri],
                    _meta=dict(ui=dict(csp=policy)))


def attach_review(transport, params, result, call):
    """Keep the status payload unchanged. Supply video evidence only to the view."""
    if params["name"] != "get_edit_status" or result.get("isError"):
        return result
    status = result.get("structuredContent") or {}
    proposal = status.get("proposalId")
    if (not proposal or status.get("operation") != "create_video" or status.get("status") != "applied"
            or params.get("arguments") != {"proposalId": proposal}):
        return result
    try:
        review = call(transport, dict(name="get_quality_report", arguments=params["arguments"]))
        data = review.get("structuredContent") or {}
        if not review.get("isError") and data.get("proposalId") == proposal:
            return {**result, "_meta": {**result.get("_meta", {}), "mbsketch/review": data}}
    except (OSError, ValueError, TypeError, KeyError, http.client.HTTPException):
        pass  # Optional evidence must never turn a successful status read into an error.
    return result

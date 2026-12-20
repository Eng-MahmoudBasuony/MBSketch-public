"""Native file selection for a previously validated local export."""
import os
from pathlib import Path
import subprocess
import sys

SUPPORTED = {"darwin", "linux", "win32"}


def _run(*command):
    try:
        subprocess.run(list(command), check=True, timeout=5, stdin=subprocess.DEVNULL,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True
    except (OSError, subprocess.SubprocessError):
        return False


def show(path, platform=sys.platform):
    if platform == "darwin":
        return _run("/usr/bin/open", "-R", str(path))
    if platform == "win32":
        windows = os.environ.get("SystemRoot")
        if not windows:
            return False
        try:
            subprocess.Popen([str(Path(windows) / "explorer.exe"), "/select,", str(path)],
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return True
        except OSError:
            return False
    if platform == "linux":
        # FileManager1 selects the file. Minimal desktops may only open its directory.
        return _run("/usr/bin/gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1",
                    "--object-path", "/org/freedesktop/FileManager1", "--method",
                    "org.freedesktop.FileManager1.ShowItems", "['" + path.as_uri() + "']", "") or _run(
                        "/usr/bin/xdg-open", str(path.parent))
    return False

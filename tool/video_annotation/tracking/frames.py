"""Bounded decoded-frame iteration with actual ffprobe presentation timestamps."""
from dataclasses import dataclass
from pathlib import Path
import subprocess

import cv2


@dataclass(frozen=True)
class VideoFrame:
    time_us: int
    pixels: object


class VideoFrames:
    def __init__(self, path: Path):
        if not path.is_file():
            raise FileNotFoundError(path)
        self.capture = cv2.VideoCapture(str(path))
        if not self.capture.isOpened():
            self.capture.release()
            raise ValueError("Video decoder could not open source")
        try:
            self.probe = subprocess.Popen([
                "ffprobe", "-v", "error", "-select_streams", "v:0",
                "-show_entries", "frame=best_effort_timestamp_time", "-of", "csv=p=0",
                str(path)], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                text=True)
        except BaseException:
            self.capture.release()
            raise
        self.closed = False

    def __iter__(self):
        origin = previous = None
        for line in self.probe.stdout:
            text = line.strip().split(",")[0]
            if not text:
                continue
            time_us = round(float(text) * 1_000_000)
            if origin is None:
                origin = time_us
            time_us -= origin
            if previous is not None and time_us <= previous:
                raise ValueError("Non-increasing presentation timestamps")
            ok, pixels = self.capture.read()
            if not ok:
                raise ValueError("Timestamp/decoded-frame count mismatch")
            previous = time_us
            yield VideoFrame(time_us, pixels)
        if self.probe.wait() != 0:
            raise ValueError("Timestamp probe failed")
        ok, _ = self.capture.read()
        if ok:
            raise ValueError("Decoded frames exceed timestamp count")

    def close(self):
        if self.closed:
            return
        self.closed = True
        self.capture.release()
        if self.probe.poll() is None:
            self.probe.terminate()
            try:
                self.probe.wait(timeout=2)
            except subprocess.TimeoutExpired:
                self.probe.kill()
                self.probe.wait()
        self.probe.stdout.close()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

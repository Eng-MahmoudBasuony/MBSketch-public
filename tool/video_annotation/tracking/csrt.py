"""CSRT adapter, subjected to the same loss and appearance contract as flow."""
import cv2
import numpy as np

from .contracts import TrackingPolicy
from .validation import ObservationGuard


class CsrtTracker:
    def __init__(self, policy=TrackingPolicy()):
        self.guard = ObservationGuard(policy)
        self.tracker = None

    def initialize(self, frame, target, viewport):
        result = self.guard.initialize(frame, target, viewport)
        self.tracker = cv2.TrackerCSRT_create()
        self.tracker.init(frame, target)
        return result

    def update(self, frame):
        if (failure := self.guard.preflight(frame)) is not None:
            return failure
        ok, rect = self.tracker.update(frame)
        if not ok:
            return self.guard.fail()
        x, y, w, h = self.guard.target
        nx, ny, nw, nh = rect
        matrix = np.array([[nw / w, 0, nx - x * nw / w],
                           [0, nh / h, ny - y * nh / h]], dtype=np.float64)
        return self.guard.validate(frame, matrix, 1.)

    def close(self):
        self.tracker = None
        self.guard.previous = self.guard.anchor = self.guard.anchor_color = self.guard.viewport_mask = None

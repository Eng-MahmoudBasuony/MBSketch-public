"""Shared conservative appearance/loss rules; no automatic reacquisition."""
import cv2
import numpy as np

from .contracts import Observation, Status, TrackingPolicy


def corners(rect):
    x, y, w, h = rect
    return np.array([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], np.float32)


def checked_rect(rect, shape):
    if len(rect) != 4 or any(not isinstance(v, int) for v in rect):
        raise ValueError("Region must contain four integer presentation pixels")
    x, y, w, h = rect
    if w < 8 or h < 8 or x < 0 or y < 0 or x + w > shape[1] or y + h > shape[0]:
        raise ValueError("Region is outside the decoded frame or too small")
    return rect


class ObservationGuard:
    def __init__(self, policy: TrackingPolicy):
        self.policy = policy
        self.status = Status.LOST
        self.previous = None
        self.anchor = self.anchor_color = self.viewport_mask = None

    def initialize(self, frame, target, viewport):
        checked_rect(target, frame.shape)
        checked_rect(viewport, frame.shape)
        x, y, w, h = target
        vx, vy, vw, vh = viewport
        if x < vx or y < vy or x + w > vx + vw or y + h > vy + vh:
            raise ValueError("Target must belong to its content viewport")
        self.target, self.viewport = target, viewport
        # Context distinguishes repeated text without depending on content labels
        # or fixture markers. Clip it to the user-selected content viewport.
        padding = round(min(w, h) * self.policy.context_padding_fraction)
        left, top = max(vx, x-padding), max(vy, y-padding)
        right, bottom = min(vx+vw, x+w+padding), min(vy+vh, y+h+padding)
        self.context = (left, top, right-left, bottom-top)
        self.anchor_color = frame.copy()
        self.anchor = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        self.viewport_mask = np.zeros(self.anchor.shape, np.uint8)
        self.viewport_mask[vy:vy+vh, vx:vx+vw] = 255
        self.previous = self.anchor
        self.status = Status.VALID
        return Observation(Status.VALID, np.eye(2, 3, dtype=np.float64), 1.)

    def preflight(self, frame):
        if self.anchor is None:
            raise RuntimeError("Tracker is not initialized or has been closed")
        if self.status != Status.VALID:
            return Observation(self.status)
        if frame.shape[:2] != self.anchor.shape:
            return self.fail(Status.CUT)
        gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        x, y, w, h = self.viewport
        difference = np.mean(cv2.absdiff(self.previous[y:y+h, x:x+w],
                                        gray[y:y+h, x:x+w])) / 255
        if difference > self.policy.cut_difference:
            return self.fail(Status.CUT)
        return None

    def fail(self, status=Status.LOST):
        self.status = status
        return Observation(status)

    def validate(self, frame, transform, confidence):
        result = self.assess(frame, transform, confidence)
        self.status = result.status
        if result.transform is not None:
            self.previous = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        return result

    def assess(self, frame, transform, confidence):
        if transform is None or not np.isfinite(transform).all():
            return Observation(Status.LOST)
        quad = cv2.transform(corners(self.target)[None], transform)[0]
        vx, vy, vw, vh = self.viewport
        lo, hi = quad.min(axis=0), quad.max(axis=0)
        if hi[0] <= vx or hi[1] <= vy or lo[0] >= vx + vw or lo[1] >= vy + vh:
            return Observation(Status.OUTSIDE)
        correlations = []
        for x, y, w, h in (self.target, self.context):
            # Sample only the small target/context windows, not full-frame warp
            # buffers. The destination is local, source coordinates remain global.
            local = transform.copy()
            local[:, 2] += transform[:, :2] @ np.array([x, y])
            recovered_color = cv2.warpAffine(frame, local, (w, h),
                                             flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP)
            mask = cv2.warpAffine(self.viewport_mask, local, (w, h),
                                  flags=cv2.INTER_NEAREST | cv2.WARP_INVERSE_MAP) > 0
            recovered = cv2.cvtColor(recovered_color, cv2.COLOR_BGR2GRAY)
            before, after = self.anchor[y:y+h, x:x+w][mask], recovered[mask]
            if len(before) < 64 or before.std() < 2 or after.std() < 2:
                return Observation(Status.LOST)
            correlation = float(np.corrcoef(before, after)[0, 1])
            color_difference = np.mean(np.abs(
                self.anchor_color[y:y+h, x:x+w][mask].astype(np.float32) -
                recovered_color[mask].astype(np.float32))) / 255
            if not np.isfinite(correlation) or correlation < self.policy.minimum_appearance or (
                    color_difference > self.policy.maximum_color_difference):
                return Observation(Status.LOST)
            correlations.append(correlation)
        return Observation(Status.VALID, transform.copy(), min(confidence, *correlations))

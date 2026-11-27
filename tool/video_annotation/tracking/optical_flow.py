"""Forward/backward checked sparse flow with robust anchor-relative similarity."""
import cv2
import numpy as np

from .contracts import TrackingPolicy
from .validation import ObservationGuard


class OpticalFlowTracker:
    def __init__(self, policy=TrackingPolicy()):
        self.policy = policy
        self.guard = ObservationGuard(policy)
        self.previous = self.points = self.anchor_points = None
        self.previous_scale = 1.
        self.velocity = np.zeros((1, 1, 2), np.float32)

    def initialize(self, frame, target, viewport):
        result = self.guard.initialize(frame, target, viewport)
        self.previous = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        mask = np.zeros(self.previous.shape, np.uint8)
        x, y, w, h = self.guard.context
        mask[y:y+h, x:x+w] = 255
        self.points = cv2.goodFeaturesToTrack(
            self.previous, maxCorners=self.policy.max_points,
            qualityLevel=.01, minDistance=5, mask=mask)
        if self.points is None or len(self.points) < self.policy.min_points:
            return self.guard.fail()
        self.anchor_points = self.points.copy()
        self.previous_scale = 1.
        self.velocity = np.zeros((1, 1, 2), np.float32)
        return result

    def update(self, frame):
        if (failure := self.guard.preflight(frame)) is not None:
            return failure
        current = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
        # Once motion is known, avoid large pyramid neighborhoods crossing
        # stationary screen chrome during a fast content scroll.
        level = (self.policy.predicted_pyramid_level if np.linalg.norm(self.velocity) >= self.policy.fast_motion_px
                 else self.policy.bootstrap_pyramid_level)
        # Screen chrome and abrupt motion need different pyramid scales. Try a
        # bounded set and commit only a candidate that passes the same appearance
        # contract. A failed candidate must not poison an otherwise valid frame.
        for candidate_level in dict.fromkeys((level, 3, 2, 4)):
            estimate = self._estimate(current, candidate_level)
            if estimate is None:
                continue
            matrix, ratio, scale, points, anchor, velocity = estimate
            if self.guard.assess(frame, matrix, ratio).transform is None:
                continue
            result = self.guard.validate(frame, matrix, ratio)
            self.velocity = velocity
            self.points, self.anchor_points = points, anchor
            self.previous, self.previous_scale = current, scale
            return result
        template = self._template_candidate(frame)
        if template is not None:
            matrix, confidence = template
            if self.guard.assess(frame, matrix, confidence).transform is not None:
                result = self.guard.validate(frame, matrix, confidence)
                points = cv2.transform(self.anchor_points, matrix).astype(np.float32)
                self.velocity = np.median(points - self.points, axis=0, keepdims=True)
                self.points, self.previous = points, current
                self.previous_scale = np.hypot(matrix[0, 0], matrix[1, 0])
                return result
        return self.guard.fail()

    def _template_candidate(self, frame):
        # Translation recovery within a still-valid segment only. Distinct peaks
        # are required; repeated lines with ambiguous identity stop safely.
        x, y, w, h = self.guard.context
        vx, vy, vw, vh = self.guard.viewport
        source = self.guard.anchor_color[y:y+h, x:x+w]
        scales = self.previous_scale * np.linspace(
            self.policy.min_scale_step, self.policy.max_scale_step,
            self.policy.template_scale_candidates)
        candidates = []
        for scale in np.unique(np.append(scales, self.previous_scale)):
            template = cv2.resize(source, None, fx=scale, fy=scale,
                                  interpolation=cv2.INTER_LINEAR)
            if template.shape[0] > vh or template.shape[1] > vw:
                continue
            scores = cv2.matchTemplate(frame[vy:vy+vh, vx:vx+vw], template,
                                       cv2.TM_CCOEFF_NORMED)
            _, score, _, position = cv2.minMaxLoc(scores)
            px, py = position
            radius = max(8, round(min(w, h) * scale / 2))
            other = scores.copy()
            other[max(0, py-radius):py+radius+1, max(0, px-radius):px+radius+1] = -1
            if score < self.policy.minimum_appearance or (
                    score - float(other.max()) < self.policy.template_peak_margin):
                continue
            matrix = np.array([[scale, 0, vx+px-scale*x],
                               [0, scale, vy+py-scale*y]], np.float64)
            candidates.append((score, matrix))
        for score, matrix in sorted(candidates, key=lambda candidate: candidate[0], reverse=True):
            if self.guard.assess(frame, matrix, score).transform is not None:
                return matrix, score
        return None

    def _estimate(self, current, level):
        next_points, status, _ = cv2.calcOpticalFlowPyrLK(
            self.previous, current, self.points, self.points + self.velocity,
            winSize=(31, 31), maxLevel=level, flags=cv2.OPTFLOW_USE_INITIAL_FLOW)
        if next_points is None:
            return None
        backwards, back_status, _ = cv2.calcOpticalFlowPyrLK(
            current, self.previous, next_points, self.points.copy(),
            winSize=(31, 31), maxLevel=level, flags=cv2.OPTFLOW_USE_INITIAL_FLOW)
        if backwards is None:
            return None
        error = np.linalg.norm((backwards - self.points).reshape(-1, 2), axis=1)
        good = (status.ravel() == 1) & (back_status.ravel() == 1)
        good &= error <= self.policy.forward_backward_px
        if good.sum() < self.policy.min_points:
            return None
        anchor, tracked = self.anchor_points[good], next_points[good]
        matrix, inliers = cv2.estimateAffinePartial2D(
            anchor, tracked, method=cv2.RANSAC, ransacReprojThreshold=self.policy.ransac_px)
        if matrix is None or inliers is None:
            return None
        ratio = float(inliers.mean())
        scale = np.hypot(matrix[0, 0], matrix[1, 0])
        step = scale / self.previous_scale
        if ratio < self.policy.minimum_inlier_ratio or not (
                self.policy.min_scale_step <= step <= self.policy.max_scale_step):
            return None
        keep = inliers.ravel() == 1
        velocity = np.median(tracked[keep] - self.points[good][keep], axis=0, keepdims=True)
        return matrix, ratio, scale, tracked[keep], anchor[keep], velocity

    def close(self):
        self.previous = self.points = self.anchor_points = None
        self.guard.previous = self.guard.anchor = self.guard.anchor_color = self.guard.viewport_mask = None

"""Small interchangeable tracker contract in decoded presentation coordinates."""
from dataclasses import dataclass
from enum import Enum
import math
from typing import Protocol

import numpy as np


class Status(str, Enum):
    VALID = "valid"
    LOST = "lost"
    OUTSIDE = "outside"
    CUT = "cut"


@dataclass(frozen=True)
class TrackingPolicy:
    # Initial experimental tolerances, not user preferences or accepted limits.
    min_points: int = 12
    max_points: int = 240
    forward_backward_px: float = 1.5
    ransac_px: float = 2.0
    minimum_inlier_ratio: float = .7
    minimum_appearance: float = .7
    cut_difference: float = .45
    min_scale_step: float = .8
    max_scale_step: float = 1.25
    bootstrap_pyramid_level: int = 4
    predicted_pyramid_level: int = 2
    fast_motion_px: float = 20.
    context_padding_fraction: float = 1.
    maximum_color_difference: float = .05
    template_peak_margin: float = .03
    template_scale_candidates: int = 10


@dataclass(frozen=True)
class Observation:
    status: Status
    # Anchor frame pixels -> current displayed frame pixels, row-major 2x3.
    transform: np.ndarray | None = None
    confidence: float = 0.0

    def __post_init__(self):
        if not math.isfinite(self.confidence) or not 0 <= self.confidence <= 1:
            raise ValueError("Observation confidence must be finite within [0, 1]")
        if self.status == Status.VALID:
            if self.transform is None or self.transform.shape != (2, 3) or not np.isfinite(self.transform).all():
                raise ValueError("Valid observations require a 2x3 transform")
            if np.linalg.det(self.transform[:, :2]) == 0:
                raise ValueError("Valid observations require an invertible transform")
            immutable = self.transform.copy()
            immutable.setflags(write=False)
            object.__setattr__(self, "transform", immutable)
        elif self.transform is not None:
            raise ValueError("Invalid observations cannot expose a stale transform")


class Tracker(Protocol):
    def initialize(self, frame: np.ndarray, target: tuple[int, int, int, int],
                   viewport: tuple[int, int, int, int]) -> Observation: ...

    def update(self, frame: np.ndarray) -> Observation: ...

    def close(self) -> None: ...

"""Deterministic synthetic screen-like fixtures, with independent ground truth."""
from dataclasses import dataclass
import math

import cv2
import numpy as np


@dataclass(frozen=True)
class Fixture:
    name: str
    width: int = 1920
    height: int = 1080
    frames: int = 48
    fps: int = 30

    @property
    def viewport(self):
        return (240, 120, self.width - 480, self.height - 200)

    @property
    def target(self):
        return (440, 470, 660, 90)

    def base(self):
        image = np.full((self.height, self.width, 3), 245, np.uint8)
        vx, vy, vw, vh = self.viewport
        image[:vy] = (38, 35, 32)
        image[:, :vx] = (52, 49, 46)
        for index, y in enumerate(range(vy + 50, vy + vh - 20, 110)):
            cv2.putText(image, "hosted: https://packages.example.com", (440, y),
                        cv2.FONT_HERSHEY_SIMPLEX, .9, (32, 35, 38), 2)
            cv2.putText(image, f"version: 1.{index}.0    company_ui", (440, y + 38),
                        cv2.FONT_HERSHEY_SIMPLEX, .9, (80, 60, 20), 2)
        x, y, w, h = self.target
        cv2.rectangle(image, (x, y), (x + w, y + h), (220, 235, 250), -1)
        cv2.putText(image, "hosted: https://packages.example.com", (x + 14, y + 34),
                    cv2.FONT_HERSHEY_SIMPLEX, .85, (20, 20, 20), 2)
        cv2.putText(image, "version: ^1.0.0   company_ui", (x + 14, y + 72),
                    cv2.FONT_HERSHEY_SIMPLEX, .85, (140, 65, 30), 2)
        # Repeat fixtures intentionally omit extra target-disambiguating texture.
        if self.name != "repeated_lines":
            rng = np.random.default_rng(20261012)
            for cx, cy in rng.integers([x + 10, y + 4], [x + w - 10, y + h - 4], (35, 2)):
                cv2.circle(image, (int(cx), int(cy)), 2, (40, 65, 90), -1)
        return image

    def frame(self, index, base):
        shift = 0.
        scale = 1.
        if self.name in ("slow_scroll", "occlusion", "cut"):
            shift = -index * 1.25
        elif self.name in ("fast_reverse", "repeated_lines"):
            shift = -220 * math.sin(index / (self.frames - 1) * math.pi)
        elif self.name == "zoom":
            scale = 1 + index * .004
            shift = -index * .75
        elif self.name == "exit_return":
            shift = -index * 38 if index < 25 else -(self.frames - index) * 38
        else:
            raise ValueError(self.name)
        cx, cy = self.width / 2, self.height / 2
        matrix = np.array([[scale, 0., cx * (1 - scale)],
                           [0., scale, cy * (1 - scale) + shift]], np.float64)
        image = cv2.warpAffine(base, matrix, (self.width, self.height),
                               borderValue=(245, 245, 245))
        vx, vy, vw, vh = self.viewport
        # Screen chrome is static, only the selected content area moves.
        image[:vy] = base[:vy]
        image[vy+vh:] = base[vy+vh:]
        image[:, :vx] = base[:, :vx]
        image[:, vx+vw:] = base[:, vx+vw:]
        lost = False
        if self.name == "occlusion" and index >= 18:
            lost = True
            if index < 32:
                x, y, w, h = self.target
                ty = int(y + shift)
                cv2.rectangle(image, (x - 4, ty - 4), (x + w + 4, ty + h + 4), (245, 245, 245), -1)
        if self.name == "cut" and index >= 18:
            lost = True
            image[vy:vy+vh, vx:vx+vw] = 255 - image[vy:vy+vh, vx:vx+vw]
        if self.name == "exit_return":
            _, y, _, h = self.target
            first_outside = math.ceil((y + h - vy) / 38)
            # Geometric truth, independent of either tracking implementation.
            lost = index >= first_outside
        return image, matrix, not lost

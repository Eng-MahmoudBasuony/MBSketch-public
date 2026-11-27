"""The same behavioral contract runs against every proof tracker."""
import unittest

import cv2
import numpy as np

from tracking.contracts import Observation, Status
from tracking.csrt import CsrtTracker
from tracking.fixtures import Fixture
from tracking.optical_flow import OpticalFlowTracker


class TrackingContract(unittest.TestCase):
    factories = (OpticalFlowTracker, CsrtTracker)

    def test_invalid_regions_and_owner_close(self):
        fixture = Fixture("slow_scroll")
        frame = fixture.base()
        for factory in self.factories:
            with self.subTest(engine=factory.__name__):
                tracker = factory()
                with self.assertRaises(RuntimeError):
                    tracker.update(frame)
                for target in [(-1, 0, 40, 40), (10, 10, 0, 50), (10, 10, 40, 40)]:
                    with self.assertRaises(ValueError):
                        tracker.initialize(frame, target, fixture.viewport)
                tracker.initialize(frame, fixture.target, fixture.viewport)
                tracker.close()
                tracker.close()
                with self.assertRaises(RuntimeError):
                    tracker.update(frame)

    def test_cut_and_loss_never_reacquire_without_explicit_initialization(self):
        fixture = Fixture("slow_scroll")
        frame = fixture.base()
        for factory in self.factories:
            with self.subTest(engine=factory.__name__):
                tracker = factory()
                try:
                    initial = tracker.initialize(frame, fixture.target, fixture.viewport)
                    self.assertEqual(Status.VALID, initial.status)
                    self.assertFalse(initial.transform.flags.writeable)
                    cut = frame.copy()
                    x, y, w, h = fixture.viewport
                    cut[y:y+h, x:x+w] = 255 - frame[y:y+h, x:x+w]
                    invalid = tracker.update(cut)
                    self.assertEqual(Status.CUT, invalid.status)
                    self.assertIsNone(invalid.transform)
                    self.assertEqual(Status.CUT, tracker.update(frame).status)
                    self.assertEqual(Status.VALID, tracker.initialize(frame, fixture.target, fixture.viewport).status)
                finally:
                    tracker.close()

    def test_occlusion_is_not_a_valid_zero_error_observation(self):
        fixture = Fixture("slow_scroll")
        frame = fixture.base()
        for factory in self.factories:
            with self.subTest(engine=factory.__name__):
                tracker = factory()
                try:
                    tracker.initialize(frame, fixture.target, fixture.viewport)
                    hidden = frame.copy()
                    x, y, w, h = fixture.target
                    hidden[y:y+h, x:x+w] = 245
                    self.assertNotEqual(Status.VALID, tracker.update(hidden).status)
                    self.assertNotEqual(Status.VALID, tracker.update(frame).status)
                finally:
                    tracker.close()

    def test_observation_cannot_expose_invalid_transform(self):
        with self.assertRaises(ValueError):
            Observation(Status.LOST, np.eye(2, 3))
        with self.assertRaises(ValueError):
            Observation(Status.VALID)
        for matrix in [np.full((2, 3), np.nan), np.zeros((2, 3))]:
            with self.assertRaises(ValueError):
                Observation(Status.VALID, matrix)
        for confidence in [-1., 2., float('nan')]:
            with self.assertRaises(ValueError):
                Observation(Status.VALID, np.eye(2, 3), confidence)

    def test_optical_flow_fast_scroll_preserves_identity_near_fixed_chrome(self):
        fixture = Fixture('exit_return')
        tracker = OpticalFlowTracker()
        base = fixture.base()
        try:
            for index in range(11):
                frame, expected, _ = fixture.frame(index, base)
                result = tracker.initialize(frame, fixture.target, fixture.viewport) if index == 0 else tracker.update(frame)
                self.assertEqual(Status.VALID, result.status)
                self.assertLess(np.max(np.abs(result.transform - expected)), 1.)
        finally:
            tracker.close()

    def test_context_cannot_keep_a_hidden_target_visible(self):
        fixture = Fixture('occlusion')
        base = fixture.base()
        for factory in self.factories:
            with self.subTest(engine=factory.__name__):
                tracker = factory()
                try:
                    tracker.initialize(base, fixture.target, fixture.viewport)
                    frame, _, _ = fixture.frame(18, base)
                    self.assertNotEqual(Status.VALID, tracker.update(frame).status)
                finally:
                    tracker.close()


if __name__ == "__main__":
    cv2.setNumThreads(1)
    unittest.main()

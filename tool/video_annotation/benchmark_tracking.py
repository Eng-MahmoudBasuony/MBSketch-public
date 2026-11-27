"""Run both proof implementations with the same decoded frames and scoring.

Run with the isolated requirements environment. Results do not qualify a shipping
engine or imply preview/export, pen contact, audio or UI performance validation.
"""
import argparse
from dataclasses import asdict
import hashlib
import json
from pathlib import Path
import resource
import time

import cv2
import numpy as np

from tracking.contracts import Status, TrackingPolicy
from tracking.csrt import CsrtTracker
from tracking.fixtures import Fixture
from tracking.frames import VideoFrames
from tracking.optical_flow import OpticalFlowTracker
from tracking.validation import corners


ENGINES = {"optical_flow": OpticalFlowTracker, "csrt": CsrtTracker}


def summarize(samples, elapsed):
    errors = [s["errorPx"] for s in samples if s.get("errorPx") is not None]
    eligible = [s for s in samples if s["expectedValid"]]
    valid = [s for s in eligible if s["status"] == Status.VALID.value]
    false_valid = [s for s in samples if not s["expectedValid"] and s["status"] == Status.VALID.value]
    return {
        "frames": len(samples), "elapsedSeconds": elapsed,
        "validCoverage": len(valid) / len(eligible) if eligible else None,
        "errorP95Px": float(np.percentile(errors, 95)) if errors else None,
        "falseValidAfterLoss": len(false_valid),
        "updateP95Ms": float(np.percentile([s["updateMs"] for s in samples], 95)),
        "updateMaxMs": max(s["updateMs"] for s in samples),
        "activeUpdateP95Ms": float(np.percentile([s["updateMs"] for s in samples if s["analysisActive"]], 95)),
        "samples": samples,
    }


def synthetic(factory, fixture, output):
    tracker, base, samples = factory(), fixture.base(), []
    previous_status = Status.VALID
    started = time.perf_counter()
    try:
        for index in range(fixture.frames):
            frame, expected, eligible = fixture.frame(index, base)
            stamp = time.perf_counter()
            result = tracker.initialize(frame, fixture.target, fixture.viewport) if index == 0 else tracker.update(frame)
            elapsed = (time.perf_counter() - stamp) * 1000
            error = None
            if eligible and result.transform is not None:
                truth = cv2.transform(corners(fixture.target)[None], expected)[0]
                predicted = cv2.transform(corners(fixture.target)[None], result.transform)[0]
                error = float(np.linalg.norm(truth - predicted, axis=1).max())
            samples.append({"timeUs": round(index / fixture.fps * 1e6),
                            "analysisActive": previous_status == Status.VALID,
                            "status": result.status.value, "expectedValid": eligible,
                            "errorPx": error, "updateMs": elapsed,
                            "transform": result.transform.tolist() if result.transform is not None else None})
            previous_status = result.status
            if index in (0, 16, 20, fixture.frames - 1):
                if result.transform is not None:
                    quad = cv2.transform(corners(fixture.target)[None], result.transform)[0]
                    cv2.polylines(frame, [quad.astype(np.int32)], True, (180, 80, 30), 3)
                cv2.imwrite(str(output / f"frame-{index:03d}.png"), frame)
    finally:
        tracker.close()
    return summarize(samples, time.perf_counter() - started)


def recording(factory, path, target, viewport):
    tracker, samples = factory(), []
    previous_status = Status.VALID
    started = time.perf_counter()
    try:
        with VideoFrames(path) as source:
            for index, frame in enumerate(source):
                stamp = time.perf_counter()
                result = tracker.initialize(frame.pixels, target, viewport) if index == 0 else tracker.update(frame.pixels)
                samples.append({"timeUs": frame.time_us, "status": result.status.value,
                                "analysisActive": previous_status == Status.VALID,
                                "confidence": result.confidence,
                                "updateMs": (time.perf_counter() - stamp) * 1000,
                                "transform": result.transform.tolist() if result.transform is not None else None})
                previous_status = result.status
    finally:
        tracker.close()
    with path.open("rb") as source:
        fingerprint = hashlib.file_digest(source, "sha256").hexdigest()
    return {"frames": len(samples), "elapsedSeconds": time.perf_counter() - started,
            "sourceSha256": fingerprint,
            "groundTruth": "Not annotated; no accuracy or coverage acceptance from this recording",
            "samples": samples}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--recording", type=Path)
    parser.add_argument("--target", type=int, nargs=4)
    parser.add_argument("--viewport", type=int, nargs=4)
    parser.add_argument("--only-recording", action="store_true")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    cv2.setNumThreads(1)
    results = {"opencv": cv2.__version__, "threads": 1,
               "policy": asdict(TrackingPolicy()),
               "sourceHashes": {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in Path(__file__).parent.rglob("*.py")},
               "engines": {}}
    for name, factory in ENGINES.items():
        results["engines"][name] = {}
        cases = [] if args.only_recording else ["slow_scroll", "fast_reverse", "zoom", "repeated_lines", "occlusion", "cut", "exit_return"]
        for case in cases:
            output = args.output / name / case
            output.mkdir(parents=True)
            result = synthetic(factory, Fixture(case), output)
            results["engines"][name][case] = result
            print(name, case, {k: v for k, v in result.items() if k != "samples"}, flush=True)
        if args.recording:
            if args.target is None or args.viewport is None:
                parser.error("Recording requires explicit target and viewport")
            results["engines"][name]["recording"] = recording(factory, args.recording, tuple(args.target), tuple(args.viewport))
    results["processPeakRssBytes"] = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    (args.output / "results.json").write_text(json.dumps(results, indent=2) + "\n")


if __name__ == "__main__":
    main()

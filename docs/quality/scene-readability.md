# Scene composition and readability

With autoDirection enabled, produceBoard fits editable text after narration
timing and before camera planning. The pass scores placements using fitted
letter height, subject proximity, margins, available wrist space and alignment
with preceding captions on the same row. It can enlarge ink by up to 17%.
It samples centerlines so an empty area inside an outline is usable. It keeps
the original placement if no candidate fits or an existing camera endpoint
would crop the proposed box.

This is a geometric heuristic for simple path diagrams of up to 48 layers.
It leaves manual layouts, locked text and anchored layers alone. Scenes with
groups, linked paths, rotations, carried artwork or unsupported images skip
the pass. The check does not guarantee clearance during camera interpolation.
Run flutter test test/automation/contracts/scene_readability_test.dart for
layout, cancellation, opt-in, undo and letter height regression coverage.

## Native comparison

The [hand framing exports](hand-framing.md) are the baseline. To isolate
composition, the benchmark applies the pass to the same repaired boards
before hand protection and native export. The create_video switch was tested
separately. Video timestamps, layer windows, narration windows and audio
packet hashes and timestamps matched across the four pairs.

| Scene | Frames | Wrist outside before → after | Selected settled ink height in pixels |
| --- | ---: | ---: | --- |
| Orbit | 315 | 68 → 33 | Title 64 → 74 |
| Rain | 235 | 0 → 0 | Rainfall 54 → 54 |
| Queue | 249 | 0 → 0 | Processor 39 → 45 |
| Sound | 218 | 12 → 12 | Frequency 54 → 60 |

Ink height uses a luminance threshold of 132 in isolated text regions 0.2 s
before the end. Wrist and palm measurements track projected joint centers
in 773 active poses. The palm went outside in six poses before and zero
after. Parts of the hand still cross the frame at the ends of the wave and
while writing Earth.

Three independent sessions of the same model reviewed all 1,017 paired
frames on chronological contact sheets with selected full-size checks.
All tied the identical 249-frame control. Orbit and Sound each won 3–0.
Rain received one preference and two ties. Two preferred the baseline
Queue because Processor sat below its neighbors. Aligning the row reduced
the top offset between Input and Processor from nine board units to zero.
Three fresh blind sessions compared all 249 corrected Queue frames to the
original. All preferred the correction for label readability and alignment.
Motion was similar. These judgments cover reduced sequential frames and
selected native details, without real-time playback or listening tests.

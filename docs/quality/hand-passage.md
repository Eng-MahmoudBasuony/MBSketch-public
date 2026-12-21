# Hand entry and withdrawal

Baseline: the four narrated clips from [the contact and transfer review](blind-video-validation.md),
including the revised Latin i in Rainfall. Each pair uses cartoon hand 2 at 30 fps.

## Scope

During directed contact playback, the four original calibrated sprites can
approach a guided first stroke during its existing delay and withdraw after
the last guided stroke. Each edge independently requires three spare frames.
The renderer skips unsupported endpoints, editing, hidden hands and completed
artwork. The approach and withdrawal are reversible functions of scene time.
The grip is sampled at the adjacent contact. The path is planned in screen
coordinates to avoid drift during a camera move. No layer or narration time
is borrowed. Existing travel between elements remains unchanged.

## Validation

Count a pixel when any RGB channel differs by at least 12 between matching
Flutter renders with and without the hand. Use the entire frame at export
resolution. Sample the existing margins up to 450 ms past the last stroke.
The counts exclude drawing frames. The original clips had no hand in those
margins. An entry or withdrawal count measures visible frames, not smoothness.

| Clip | Total frames | Entry frames | Withdrawal frames |
| --- | ---: | ---: | ---: |
| Orbit | 315 | 1–4 | 196–201 |
| Queue | 249 | 1–4 | 214–220 |
| Rain | 235 | 1–4 | 201–208 |
| Sound | 218 | 1–5 | 183–187 |

In an intermediate Queue render, 47 pixels reappeared in frame 220 after
two empty frames. Bounding the arc by the right-edge clearance removed the
gap. In all four final clips the visible pixel count declined monotonically
during withdrawal, then stayed at zero through the sampled window.

The four exports passed the native verification fixture. Compare the 1,017
video timestamps, layer windows and speech windows, and the copied audio
packet hashes and timestamps against the baseline. All matched. First and
last scene frames, hidden-hand rendering, the short-window fallback, edge
geometry and cached versus uncached drawing have regression coverage in
`test/automation/contracts/hand_passage_test.dart`.

The brief lead-ins still make entry fast. Contact close to the board edge can
leave the wrist outside the frame. Adjusting the camera, the composition or
the time available to an active stroke is outside this change.

## Blind review

Three sessions per round compared randomized pairs, with two new reviewers
and one returning reviewer for the final round. Each inspected all 27 pages
of paired frames (1,017 plus 249 for an identical control). In the final
round all 12 choices favored the revised motion and all three controls tied.
Reviewers saw an improvement at the margins and no consistent difference
during writing. The assessment used reduced chronological frames, not
real-time viewing or a human panel. These sessions used the same model.

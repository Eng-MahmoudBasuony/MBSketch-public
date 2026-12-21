# Adaptive hand scale and framing

The [entry and withdrawal clips](hand-passage.md) are the baseline. The renderer
uses the original narration clock, guided tip and grip direction. It estimates
wrist clearance in the camera viewport and bounds scale changes in both time
directions. This allows the hand to shrink before an edge and recover gradually.
A cached track samples at most 2,401 positions. All lookups are seekable.

Only directed contact playback with the four original hands and a fully guided
scene is eligible. Static, raster, routed or exiting elements disable the fit.
The automatic camera uses at most 11% additional margin, only without authored
camera moves and with at least 0.6 s to restore the full board. This can make
labels smaller during drawing. The authored Orbit camera is untouched.

## Export comparison

The four cartoon hand 2 clips have identical video presentation timestamps
across 1,017 frames, audio packet hashes and timestamps, layer starts and
durations, and speech windows. A second export after caching eligibility
matched all decoded frame hashes of the reviewed version.

At 30 fps, project the calibrated wrist pivot and the mean of the three finger
pivots through their animated mesh triangles, writing offset, tilt, rotation,
scale and camera. Count points outside the frame during active poses, including
transfers but excluding arrival and withdrawal. This does not measure every
pixel of the hand or forearm. Compare screen scale between consecutive poses.

| Scene | Poses | Wrist outside before → after | Palm outside before → after |
| --- | ---: | ---: | ---: |
| Orbit | 191 | 163 → 68 | 57 → 6 |
| Rain | 196 | 28 → 0 | 7 → 0 |
| Queue | 209 | 183 → 0 | 0 → 0 |
| Sound | 177 | 135 → 12 | 25 → 0 |
| Total | 773 | 509 → 80 | 89 → 6 |

Peak absolute step in screen scale fell from 0.19238 to 0.01133.
The tip retained its board coordinates on all measured frames. Entry and
withdrawal were checked with visible versus hidden hand renders. Both still
have contiguous visible frames at each end. The tip can still approach the
right border of the wave, and the hand is cropped below the Sun label.

Three separate blind sessions of the same model reviewed 27 chronological
pages each, covering all 1,017 pairs and a 249-frame identical control.
The updated motion won 12 of 12 choices, with three ties on the control.
Review used reduced frames with selected native checks, without real-time
playback. Reviewers still observed edge cropping and smaller lettering.

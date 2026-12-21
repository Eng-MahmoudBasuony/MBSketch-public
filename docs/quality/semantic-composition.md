# Semantic scene composition

With automatic direction and narration enabled, the production path passes
the reordered script to caption composition after speech alignment and before
camera planning. No additional client request or new project setting is needed.

Each line owns its original layer count. The planner matches Arabic or English
cue words to the measured ink bounds of the paths in that group. A horizontal
line can occupy a tall SVG viewport, so the planner uses the existing sampled
stroke envelopes. The rules propose label centers to the existing placement
scorer. They do not reorder or redraw paths.

| Narrated relationship | Geometry required | Placement |
| --- | --- | --- |
| Orbit | Enclosing path, central and peripheral bodies | Place the peripheral label inward at the level of the central body |
| Sequence | Aligned row with a connector in each gap | Anchor the labels to their respective columns and a common top |
| Descent | Three vertically separated stages with two captions in the lower gap | Stack both captions under the middle stage |
| Measurement | A narrow horizontal axis under a wider-height plot of similar width | Center the quantity close to the axis |

The rules are deliberately narrow. Negative, conditional or conflicting
cues recognized by the parser, unmatched geometry and mismatched layer counts
fall back to [ordinary caption placement](scene-readability.md). This is
heuristic matching. It cannot infer arbitrary relationships from photographs,
verify the meaning of an unknown label, or replace missing diagrams.

Overlapping target pairs defer their mutual collision check. The final proposal
is discarded if either label remains too close. Existing camera, editability,
anchor and timing guards still apply. The direct narrated creation test exposed
this issue because the two raw Rain labels overlap before repair.

## Verification

Run the semantic composition and scene readability tests under
`test/automation/contracts`. The MCP compatibility contract includes both.
Native benchmarks hold narration and the previous repaired board constant.
They compare the prior readability pass with the script-aware pass before
hand protection and export. A separate native DesktopSession test invokes
`create_video` with automatic direction, checks narration, and undoes each edit.

| Scene | Decoded frames | Active hand poses | Wrist center outside before → after |
| --- | ---: | ---: | ---: |
| Orbit | 315 | 191 | 33 → 21 |
| Rain | 235 | 196 | 0 → 0 |
| Queue | 249 | 209 | 0 → 0 |
| Sound | 218 | 177 | 12 → 12 |

All 1,017 video timestamps, layer windows, speech windows, audio packet hashes
and audio packet timestamps matched. No palm center left the viewport. These
measurements do not account for every pixel of the forearm or prove that a
word is semantically synchronized with the original recording.

## Blind review

Three independent sessions of the same model each inspected 27 chronological
pages covering all 1,017 paired frames plus a 249-frame identical control.
Reviewers checked native samples in addition to reduced frames. This was
visual inspection without real-time listening. The control tied in all three.

| Scene | New | Tie | Previous | Finding |
| --- | ---: | ---: | ---: | --- |
| Orbit | 3 | 0 | 0 | Grip visible around 4.5–5.3 s. Earth is now between the two bodies and its association is less explicit. |
| Rain | 3 | 0 | 0 | Labels closer to the falling drops. The hand still covers part of the water. |
| Sound | 3 | 0 | 0 | Caption closer to the axis. The hand still clips at the waveform ends. |
| Queue | 0 | 3 | 0 | Shifting labels about six pixels had little effect. Right edge clipping remains around 7.1 s. |

The post-fix native re-export reproduced every reviewed decoded frame, hand
track and audio packet. Direct creation on the raw overlapping Rain inputs
now leaves about 20 board units between the two caption boxes. No general
claim of improvement on unrelated scenes follows from these four examples.

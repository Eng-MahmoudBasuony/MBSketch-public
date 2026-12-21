# Semantic scene graph and object relationships

The [previous composition pass](semantic-composition.md) proposed caption
positions for a single phrase. Automatic direction now builds an in-memory
graph for each eligible scene after narration alignment. Graphic IDs identify
the endpoints. The graph lives for one production request. It does not add
saved project data, change drawing order or require another MCP call.

| Link | Evidence and use |
| --- | --- |
| Caption → object | A spatial match assigns a single owner. Translations can share one owner. A later caption-only cue can use a unique nearby earlier subject. |
| Peripheral body → center | The closed diagram layout supplies the orbit and both subjects. Try positions near each body, with alternatives when an outline blocks the nearest candidate. |
| Source → destination | Reuse validated arrowhead geometry and require unique endpoints. Existing native arrows retain their recorded endpoint IDs. Never reverse arrows for RTL text. |
| Source → falling marks → destination | Keep the related captions together below the middle stage. |
| Axis → plot | Position the quantity by the axis. |

The camera protects directly related objects that have already appeared.
A connector cannot extend an earlier shot before it is drawn. There is no
transitive expansion across the entire diagram. Explicit camera moves stay
untouched. The graph does not reroute authored arrows, move the artwork
itself or infer arbitrary object identities from images. Unsupported layouts
keep the existing placement rules. Ambiguous endpoints receive no flow edge.

## Evidence

Native exports use the previous four repaired, narrated boards, with the
same timing, pre-existing camera settings, hand protection and export path.
A separate DesktopSession test exercises narrated create_video, automatic
direction and Undo on the raw four inputs. The single-line benchmarks do
not establish multi-line camera behavior. A two-line camera test verifies
that the selected close-up includes both the earlier subject and its label.

| Scene | Video frames | Active hand poses | Wrist center outside before → after |
| --- | ---: | ---: | ---: |
| Orbit | 315 | 191 | 21 → 22 |
| Rain | 235 | 196 | 0 → 0 |
| Queue | 249 | 209 | 0 → 0 |
| Sound | 218 | 177 | 12 → 12 |

All timestamps, layer intervals, speech intervals, audio packet hashes and
audio packet timestamps matched. No palm center left the frame. The extra
wrist-center crossing was at frame 132 (4.4 seconds). These measurements
cover projected landmarks, not the entire silhouette. Queue had identical
decoded pixels. Its graph preserves the existing row and two directed links.

## Blind review

Three independent sessions of the same model each inspected 27 chronological
pages spanning every paired frame and selected native details. Review was
visual, without real-time playback or listening. Each reviewer received a
different randomized order, including a 249-frame identical control.

| Pair | Preferred graph | Tie | Preferred previous |
| --- | ---: | ---: | ---: |
| Orbit | 3 | 0 | 0 |
| Rain | 3 | 0 | 0 |
| Sound | 1 | 2 | 0 |
| Queue | 0 | 3 | 0 |
| Control | 0 | 3 | 0 |

All three identified a clearer Earth association. The label's horizontal
gap from the small body's authored box fell from 46 to 19.6 board units.
The bilingual captions moved about ten units closer to the falling marks.
The review did not establish a perceptible improvement in motion smoothness.
A second export reproduced the reviewed frames, hand tracks and audio.

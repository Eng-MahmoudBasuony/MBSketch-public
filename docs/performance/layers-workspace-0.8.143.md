# Layers performance review — local candidate 0.8.143+208

2026-10-12, Africa/Cairo. This is a local candidate, not a published release.
Acceptance remains pending until the required checks and remaining frame-tail
investigation finish. No push, tag or publication is authorized by this report.

## Ownership and code review

- `EditorCubit` owns document changes, plan invalidation and Undo/Redo. The
  navigation Cubit borrows it; the move Cubit owns a temporary captured draft.
  Pure `LayerOperations` and the shared drawing-order policy calculate results.
  Presentation sends intent; there is no second persisted layer order.
- Unchanged selection/navigation no longer emits duplicate state. Immutable
  selection retains identity during unrelated state copies. Each mounted row
  observes its own selection bit; unchanged headers and artwork remain mounted.
- Library/timeline widgets retain identity across selection-only updates.
  Project/plan/scene/busy inputs invalidate the timeline; owner rebuilds still
  refresh scope, language, theme and other presentation inputs. Search/filter
  indexes depend on the immutable graphics list; selection filters depend on
  both source IDs and selection identity.
- Move choices prepare one immutable result and preview-position list. Read,
  render and apply reuse it. Existing epoch/order/group validation rejects stale
  drafts; applying uses the existing single document-history commit.
- Artwork previews borrow canonical store Futures instead of serializing keys
  containing embedded fonts. Identity changes request the store again; canonical
  cached Futures preserve existing artwork across geometry/timing updates.
- Drawing eligibility previously searched large SVG strings from the board
  toolbar during rebuilding. Weak immutable-graphic keys now cache positive and
  negative results without retaining old documents. A compiled escaped literal
  accelerates cold searches and preserves the original full-source matching,
  including legacy marker positions. Hidden/locked/imported-artwork guards remain.
- Widget owners dispose input controllers and subscriptions; the editor owns
  borrowed artwork/reveal dependencies. Dialog sessions close after route
  completion. No new manager, speculative interface or background worker was
  introduced for sub-millisecond commands.

## Measurement protocol

Native macOS Profile, M4 Pro, Impeller/Metal, independent QA bundle and full project
copy. Actual Hosted contains 20 graphics; the larger fixture contains ten detailed
copies (200 graphics), preserving scene audio. These are editing measurements,
not a new audible-playback or export acceptance test.

One pre-optimization baseline and three fresh final-source runs: 50 selections
with canvas-to-list reveal, then 24 timing, order and batch commands per scene,
80ms between commands, with frame delivery drained between phases. No build or
test suite ran during these measurements. Allocation profiles explicitly collect
GC before/after work. CPU sampling begins only after the measured frame phases.

Times below are milliseconds. Build and raster are separate frame components;
command-to-first-raster includes frame scheduling and is not physical
input-to-display latency. The threshold is 16.667ms per component at 60Hz.

| Graphics / operation | Baseline build P95 | Current build P95 range | Current raster P95 range | Current first-raster P95 range | Current build/raster over budget |
|---|---:|---:|---:|---:|---:|
| 20 selection | 5.841 | 2.486–2.580 | 3.837–3.871 | 14.148–14.344 | 0/0 of 1650 |
| 20 timing | 5.301 | 4.710–4.895 | 4.475–4.661 | 13.005–14.503 | 0/0 of 533 |
| 20 order | 6.182 | 5.355–5.485 | 4.430–4.560 | 14.000–14.360 | 1/0 of 522 |
| 20 batch | 5.001 | 4.788–4.896 | 4.558–4.615 | 13.826–14.370 | 1/0 of 464 |
| 200 selection | 6.199 | 2.968–3.072 | 3.315–3.362 | 13.061–13.881 | 0/0 of 1647 |
| 200 timing | 5.440 | 4.905–5.062 | 3.768–3.906 | 12.676–13.297 | 0/0 of 528 |
| 200 order | 6.748 | 6.127–6.208 | 3.896–4.011 | 13.344–17.911 | 1/0 of 527 |
| 200 batch | 5.013 | 4.974–5.091 | 3.874–3.986 | 12.665–16.843 | 3/0 of 490 |

Selection build P95 falls about 56–57% on Hosted and 50–52% on the larger scene.
Raster selection P95 is slightly higher than the single baseline (3.625/3.122ms);
this is not a uniformly faster result. Large-scene batch P95 also crosses the
single baseline of 5.013ms in two runs. Six build-tail frames remain, maximum
21.260ms. **These results do not establish zero jank or satisfy a universal
zero-delay claim.** Remaining tails require correlation with frame/CPU traces.

The separate draft phase times data calculation and a forced frame; it does not
mount the actual dialog. It must not be reported as dialog UI latency. Framework
dragging also includes a 250ms drop animation before its order callback. This is
separate from command execution and frame stalls; the existing proxy/cancel
behavior has not been bypassed through private framework APIs.

## CPU and memory

Correlated CPU stacks confirmed `drawingBoard → canEditStyle → styleOf →
_readStyle → contains/indexOf` during selection. After weak caching alone, this
path appeared in 103–135 of 582–665 samples; after compiled literal lookup, it
appeared in 12–19 of 507–553 samples in the same separate selection workload.
These are sampling proportions, not a whole-app throughput benchmark. Original
pre-feature CPU sampling was disabled; no original CPU baseline is claimed.

A separate scalar test on an actual 3,552,687-character SVG repeated 200 searches:
String search 1.301–1.310s versus compiled literal 0.249–0.251s. A marker appended
at the end also matched identically and showed the same improvement. This scalar
test is not frame acceptance; native measurements above remain authoritative.

Post-GC Dart heap remains approximately 625.686–625.688MB (20) and
627.604–627.693MB (200), versus baseline 625.683/627.645MB. Single workspace,
navigation owner and list owner remain; mounted row counts are 9/14 and scroll
controllers remain 10, matching baseline. This bounded workload is not a proof
that every route lifecycle is leak-free.

RSS is separate: baseline 1.921/2.436GB, current 1.883–2.240GB (20) and
1.605–2.563GB (200). The highest samples are about 17%/5% above baseline, despite
other samples being lower. Native/GPU pools and allocator variance are not
attributed; memory-neutrality is not claimed. Strings/embedded asset storage
dominate the Dart class totals, rather than the new layer controllers.

## Validation and retained evidence

- New cache/ownership regressions reproduced the old behavior before their fixes.
  Final focused drawing/cache tests: 16 passed. Analysis: no issues.
- Expanded permanent contract: `layers-workspace`, including style cache,
  conservative imported artwork, existing drawing editing and all layer workflows.
- Final isolated permanent gate: **230 passed**, 14:42. Full suite: **1708 passed**, 3 existing opt-in skips, zero failures, 10:51. macOS Release: **190.6MB**, successful. The skipped audio/performance reviews are not new acceptance for prior audio features.
- Bilingual release notes/package metadata synchronized; frozen validation source
  hashes are unchanged at the time of this report.
- Earlier full/gate runs executed concurrently and timed out in UI tests; their
  failed logs remain. The isolated geometry/library/script run passed 25 tests,
  and the final gate subsequently passed the previously timed-out image cases.
  The original failure mechanism has not been conclusively attributed.

Evidence is retained under ignored `artifacts/layers-performance-review/`:
`baseline-interactions.log`, `literal-interactions-{1,2,3}.log`, complete CPU JSON,
`matched-metrics.json`, `literal-source-hashes.json`, red/green cache tests and
every failed/superseded validation log. Superseded weak-cache-only measurements
remain distinct from the final compiled-literal measurements.

# Tracking proof checkpoint

This is a measured prototype checkpoint, not a completed video annotation feature.
All original video files remain unchanged. Python/OpenCV dependencies live only in
`artifacts/video-annotation/venv`; they are not shipping app dependencies.

## Actual input and experiment

The supplied `videos/اول جزء /Android Studio.mp4` is 3172×2160, approximately
15.162 seconds, 30 fps, with audio. It is useful for native import/audio/high
resolution validation, but shows typing rather than meaningful scroll and zoom.
An earlier candidate decoded 453 frames; this unannotated result establishes no
accuracy acceptance. The 49.4-second 1080p MOV beside it includes rendered
whiteboard scenes and is not a natural scrolling accuracy fixture.

A separate real Chrome screen capture of an authored local page produced a
29.982-second 1182×960 recording with 1561 VFR frames. It contains scroll, reverse
scroll and a CSS zoom change. The later exit/return UI actions were outside the
capture period, so this recording does **not** prove real exit/return behavior.
Those cases are covered only by synthetic fixtures so far.

The page contains repeated text and one known highlighted row. Tracking uses an
interior text target and surrounding image context; it does not read the fixture
marker, CSS state or telemetry. Ground truth is independently derived from the
border and the page's two authored zoom states. This is a controlled recording,
easier than arbitrary user content; its accuracy is not a general guarantee.

## Results for the current proof candidate

Exact evidence:
- `artifacts/video-annotation/proof-10/results.json` — matched synthetic cases.
- `artifacts/video-annotation/browser-proof-08/results.json` — actual recording,
  source fingerprint, policy/source hashes, every actual PTS and observation.
- `artifacts/video-annotation/browser-score-09.json` — final independent scorer
  including zoom/right-edge clipping; previous scorers excluded that portion.
- `artifacts/video-annotation/contracts-06.log` — six shared/focused Python tests.

| Case | Sparse-flow valid coverage | Error P95 | False valid after loss |
|---|---:|---:|---:|
| Synthetic slow scroll | 100% | 0.010 px | 0 |
| Synthetic reverse scroll | 100% | 0.016 px | 0 |
| Synthetic gradual zoom | 100% | 0.675 px | 0 |
| Synthetic repeated lines | 100% | 0.016 px | 0 |
| Synthetic occlusion | 100% before loss | 0.007 px | 0 |
| Synthetic cut | 100% before cut | 0.007 px | 0 |
| Synthetic exit/return | 100% before exit | 0.001 px | 0 |
| Controlled actual scroll/reverse/zoom | 1561/1561 | 2.257 px | No >4px valid errors in scored frames |

Actual controlled maximum error: 2.260 px. CSRT with the same validity contract
lost the wide text target on its first update: 1 valid frame out of 1561. Its zero
error on that initial frame is **not** evidence of good tracking. Choose sparse
flow provisionally for the next integration step; CSRT is not accepted. This is
a comparison of these configured implementations, not every possible CSRT setup.

Earlier sparse-flow candidates silently matched the wrong repeated row, or lost
it prematurely. They remain in separate `proof-*`, `browser-proof-*` artifacts.
Do not pool their coverage/error with the passing candidate. Early scorer trials
also failed to tolerate compressed antialiased borders; the final scorer records
its own source hash and uses no tracker output to calculate ground truth.

The current candidate combines forward/backward sparse points, robust similarity
fit, target **and** context appearance/color checks, and bounded distinct-template
peaks across scale candidates while the segment is still valid. Once invalid,
reacquisition remains explicit. Context must not keep an occluded target visible;
that rule has a focused regression test.

## Analysis performance, not UI frame performance

On the controlled recording, the final prototype analysed 1561 frames in 26.534s.
Active update P95 is approximately 15.07ms; maximum is 470.84ms at recovery/search.
This includes neither a Flutter playback loop nor a shipping worker boundary.
Slow fallback searches must run during offline preparation, never per preview
frame. Analysis may be slower than real time at larger resolutions or ambiguous
content. No native playback smoothness claim follows from these results.

Synthetic 1080p active P95 values are about 34.6ms for ordinary tracking; the
exit/loss transition has a 485ms outlier and occlusion a 501ms outlier. They are
reported rather than hidden by averaging in cheap stopped-tracker updates.
Only matched real-candidate data can support a later optimisation comparison.
Process peak RSS is recorded, but no retained-heap or repeated-run memory-growth
acceptance has been performed yet.

## Native seek probe

`probe_native_seek.swift` uses AVPlayerItemVideoOutput on the captured VFR video,
with exact paused seeks, actual display PTS, borrowed output removal and player
cleanup. `native-seek-01.json` reports six successful seeks including first/last,
backward and repeated first-frame requests. Displayed PTS matched requested PTS;
observed seek-to-pixel latency was about 5.1–17.0ms in this bounded run.
`native-seek-02.json` is retained separately as a repeat.

This supports investigating an AVFoundation adapter. It does not prove a Flutter
texture, continuous playback, AV sync, 24/30/60 fps/rotation compatibility or a
long-video memory/performance gate. The standalone probe uses compatibility API
overloads that the macOS 27 SDK marks deprecated; warnings are preserved in logs.
The production adapter must implement the appropriate platform/version path.

## Independent application foundation

Six Flutter tests verify timing/conflicts, exact VFR lookup, immutable path data,
partial replacement/manual overrides, target/source identity, cancellation and
late-result rejection. The permanent `video-annotation-foundation` contract runs
these tests; `regression-foundation-02.log` passed. `flutter analyze` passed in
`analyze-03.log`. Mock cancellation verifies ownership calls, not termination of a
real native worker; that remains a required integration contract.

4703 baseline files were hashed again. Only the regression catalog changed, by
adding the independent foundation contract. No baseline files are missing. Existing
renderer/editor/audio/serialization files retain their baseline hashes.

## Remaining acceptance gates

The feature is not available in the app yet. Shipping engine packaging/cancellation,
natural unhighlighted scrolling accuracy, real exit/return/cut/occlusion, long/4K
workloads and memory growth remain open. Then integrate independent video/audio
workspace, shared hand/ink rendering, editing/history, versioned storage/relink and
actual MP4 export, with the full localization, regression, native and Release gates
in the approved plan. Do not publish or claim end-to-end completion from this proof.

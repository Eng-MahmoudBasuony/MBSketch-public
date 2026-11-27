# SVG / WPF acceptance — 0.8.24+89

This report distinguishes implemented corrections, measured agreement, and
unclosed scope. It is not a pixel-perfect or full-application parity certificate.

## Original five work areas

| Area | Implemented and checked | Remaining qualification |
| --- | --- | --- |
| Curves, dashes and bounds | Fine bounded stroke outlines under transforms; positive dash patterns and SharpVectors offset units; round joins; shared settled bounds | Exact WPF mathematical bounds are not equal in every case. Some unprocessed zero-offset identity dashed curves retain conservative bounds (up to 4.483 units in this corpus). Effects, filled-and-stroked paths, zero dash entries, excessive geometry and CSS remain on the prior renderer. |
| Drawing in progress | WPF flattening for ellipses; rectangle starting point; glyph contour order/start/closing edge; 78 SVG local-progress images and 12 text images | These samples do not cover every clip/effect, script, font or progress value. |
| Defaults and inheritance | Numeric presentation attributes on SVG/groups/paths; actual WPF default miter 10 versus local round-cap miter 1; inherited/local limit distinction | CSS/class/inline-style resolution in the compatibility rewrite is still excluded. Original SVG rendering remains available. |
| Primitives and text | Ellipse/circle animation checked against 18 primitive fixtures; affine primitive stroke outlines; same-file Noto Sans outlines and font-based line spacing | Rounded rectangles, other fonts, decorated text and Arabic WPF comparison are not closed. Arabic shaping is unchanged. |
| Combined rendering | Headless capture runs the unmodified original SceneTimelineEngine on a composed SVG scene with delays, final fills and camera motion | Data-only model adapters are used; this is not a run of the full editor, a multi-scene project round-trip, or an audio/encoded-video comparison. |

## SVG evidence

`tool/reference_svg/evidence/windows-34661193599` contains the 108-case capture
(reference commit `07592c3`). Four cases are text; the other 104 are SVG.
The Flutter comparison retains the same input SHA, actual Windows images, old
compiler output, and current output. At 4× resolution and alpha >16, 81 SVG
silhouettes improve and 23 retain the same difference count; none worsens.
Maximum corrected silhouette difference is 328 pixels. This is nonzero.

The pre-existing raw compiler bounds harness explicitly keeps raw compiler
bounds paired with raw compiler pictures. `SvgContours.parse` now exposes the
same settled bounds as ArtworkStore by default. Original SVG paths are retained;
closed SVG animation now includes the closing segment materialized by WPF. `resolveSettledBounds: false` is for raw renderer diagnostics.
No existing pixel-containment assertion or tolerance was removed.

SharpVectors 1.8.5 divides dash lengths by pen width but passes dash offset to
WPF without division. The compatibility outline intentionally reproduces those
WPF units. It must not be described as the SVG specification's offset rule.

## Text evidence

The reference resolves the isolated NotoSans-Regular.ttf, records the resolved
FontUri and SHA-256, and the test verifies that SHA against the Flutter font.
Earlier captures using the font directory accidentally selected Bold: their
text results are rejected, not treated as Flutter bugs.

Four strings (including multiple lines), 101 samples per contour, agree within
0.001 document units. The observed maximum is about 0.000710. Settled outlines
retain their original glyph curves. Animation uses explicit closure, reversed
contour order and a canonical upper starting vertex, followed by WPF HFD.
Multiline layout uses the font's metrics instead of the former constant 1.35.
There is no claim that all fonts/scripts share the measured contour ordering.

## Composed-scene evidence and closing-edge correction

The unchanged original `SceneTimelineEngine.cs` is captured in Windows run
34664627400. Its source SHA (allowing only LF/CRLF conversion), input SHA and
scene duration are asserted by `test/scene_wpf_reference_test.dart`.
Twelve 2880×2160 frames exercise delays, two graphics, completed color and zoom.
The first comparison exposed a real closed-curve reveal mismatch: the raw parser
excluded Z, whereas WPF flattening emits an explicit closing line. SVG animation
now includes it; raw explicit-segment helper behavior remains available and tested.
Saved duration is unchanged; the intermediate pace of closed SVG strokes changes
intentionally to match the captured original.

Before correction, two partial frames had 654 and 1160 unmatched ink pixels more
than two raster pixels from the reference silhouette. After correction the maximum
across all 12 is six. RGB differences remain (maximum 1425 pixels): no exact raster
match is claimed. Fixed regression limits are eight distant pixels and 1500 RGB
pixels at this fixed resolution. These are half-unit edge-neighborhood and sampled
scene checks, not proof for every scene or an encoded video.

## Safety and limits

- Original SVG strings, project durations, assets and saved project data are not rewritten.
- The existing Arabic shaper and decorated text animation path are retained.
- Curve subdivision and dash expansion have bounded work; unsupported input falls back.
- Stroke and text correction tests run alongside the full pre-existing regression suite.
- Numerical/raster residuals and untested cases above remain open, not silently closed.

## Final local validation

- `flutter analyze`: no issues.
- `flutter test --dart-define=NATIVE_EXPORT_TEST=true --concurrency=1`: 260 passed.
- Python reference comparator tests: 17 passed.
- `flutter build macos --release`: built MBSketch.app (158.0 MB).
- Release catalog sync check and `git diff --check`: passed.

An initial concurrent full-suite run stalled in the language widget test. That
unchanged test passed in isolation and the complete sequential run passed. It is
not counted as a successful concurrent run. Windows capture steps produced the
retained evidence; their overall legacy strict-comparison workflows remain red
and are not reported as passing CI. No running user editor or project was replaced.

# Remaining original-app parity work

Current source audit: 2026-09-12. This is the current backlog; PORT_STATUS.md is
historical and contains superseded statements. No full carbon-copy claim.

The five SVG work areas now have explicit acceptance evidence and remaining
qualifications in [SVG_PARITY_ACCEPTANCE.md](SVG_PARITY_ACCEPTANCE.md).
Release 0.8.24 corrects supported curved/dashed outlines, default/inherited pens,
primitive and Noto Sans animation, and shares corrected bounds. Broad labels in
the historical detail below must not be read as saying those corrections are absent.

| Area | Current implementation / evidence | Still required |
| --- | --- | --- |
| Graphics editing | Selection, ordering, lock/hide, grouping, clipboard, alignment, undo/redo | Reference interaction fixtures for complex selections |
| Saved library | Indexed per-entry storage with legacy migration, storage search and pages of 20 (0.7.34); rename/delete, batch import and cleanup | Large real-library memory/startup benchmark; injected failure/restart at all seven writes passes for a six-entry migration (not a physical power-loss test) |
| SVG drawing | Curves/arcs, closed-edge timing, supported transformed/dashed pen outlines and inherited defaults; 104 SVG settled comparisons, 78 local-progress frames and a 12-frame original-engine scene in 0.8.24 | Exact stroke bounds in all cases; CSS/effects/fill-and-stroke compatibility rewrite; rounded rectangles; broader captured scenes. See SVG_PARITY_ACCEPTANCE.md for measured residuals and exclusions. |
| Text | HarfBuzz Arabic/BiDi and imported fonts; four exact-file Noto Sans WPF strings including multiline, contour sample error below 0.001 units in 0.8.24 | Other fonts, Arabic and decorated text against WPF; exact raster matching |
| Camera | 640 C# formula cases plus a captured composed SVG scene with zoom in 0.8.24 | Broader pan/zoom, text and transition frame combinations |
| Transitions | Camera-aware overlays; completed outgoing scene snapshot and terminal hold (0.7.29); preview/export pixel checks | Captured WPF comparison across transition types and camera states |
| Audio | PCM trim/mix/delay/loop tests and native playback smoke | Device timing, bundled-Windows-FFmpeg output comparisons, codec matrix |
| Projects | Metadata and embedded assets, originals import | Diverse original project round-trips including missing linked files |
| Export | Native MP4/ProRes and PNG; browser MP4 | Long export/cancel UI stress, Final Cut import/compositing checks |
| Platforms | macOS execution; builds recorded separately | Windows/Linux and real Android/iOS device execution; WPF harness executed on a Windows GitHub runner; full Windows app not yet exercised |
| Performance | Cached geometry/compiled camera | Same-project Release benchmarks against WPF; memory measurements |

## Deliberate differences already documented

- Keep future strokes hidden, rather than relying on thin-pen dash gaps.
- Repeat the selected music interval fully; local execution of original input
  trim arguments can stop music early.
- Preserve user-requested MBSketch identity, Arabic/English UI, custom menus,
  transparent/background options and improved dialogs instead of old WPF layout.

## Acceptance evidence needed to close the port

Run the same assets/fonts/projects in an original Windows build and MBSketch;
retain app versions, frame rate, dimensions, FFmpeg/font versions and inputs.
Compare captured frames at start, stroke corners, scene ends, camera transitions
and end hold; compare decoded audio and Release time/memory. Numeric unit tests
and successful platform compilation are not substitutes for this evidence.

## Historical SVG audit before 0.8.24

The following is retained as history, not the current completion checklist:

Dash phase/subpath reset fixed in 0.8.8; curved dash cuts corrected in 0.8.9; dash transforms corrected in 0.8.10; positive numeric straight-line dash bounds resolved in 0.8.11; supported curved dash envelopes added in 0.8.12 (54 raster cases, conservative); straight bevel/miter edges tightened in 0.8.14 (108 raster cases; WPF differences remain); analytic extrema in 0.8.13: 2/6 new Windows bounds match, one 0.000947-unit enclosure shortfall; exact stroke bounds (including dashes), WPF flattening tolerance and actual SharpVectors geometry/frame comparison. Harness: `tool/reference_svg`; 36 original plus 108 join and 36 primitive Windows/WPF captures recorded; 0.8.15 corrects explicit straight solid butt-cap miter-limit-1 and repeated-bevel joins in settled artwork (three measured WPF silhouette differences reduced from 593 to 46 pixels at 4×; ordinary bevel remains 44); 0.8.17 adds square/round caps for the supported explicit straight cases (eight more Windows PNG comparisons; dimensions within 0.00001 units); curves, dashes, implicit/default miter limits and animated clipped joins remain open; 0.8.20 adds finite nonsingular matrix transforms on supported straight strokes and ancestor groups (12 Windows raster cases improve; 0.8.21 adds validated named transforms/sequences and corrects skew angle units, verified by 14 equivalent-matrix fill/stroke comparisons; 0.8.22 adds closed straight contours with 12 new Windows captures; 0.8.23 composes multiple supported straight subpaths with opacity/timing regression coverage (no new Windows capture); curved and dashed geometry remains open); 0.8.19 adds larger explicit limits for supported straight paths (18 new Windows cases, bounds within 0.00001 units, raster error improves or is unchanged); 0.8.18 supports explicit values that SharpVectors collapses to limit 1 (18 Windows cases at width 12, requested 1/4/10); reference miter-limit source rule identified; curve fixture length differs by about 0.0802%; cubic C/S flattening corrected in 0.8.4 (tested max position delta now 0.000016 units); quadratic Q/T verified against 8 Windows cases in 0.8.5; 6 arc cases verified in 0.8.6; primitive/text flattening still open; 0/36 exact bounds matches, three material enclosure differences after 0.7.36; see tool/reference_svg/README.md

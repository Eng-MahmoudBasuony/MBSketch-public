# SharpVectors/WPF measurement harness

Status: **executed on Windows via GitHub Actions** using .NET 10.0.12 and
SharpVectors 1.8.5.0. Run:
https://github.com/Eng-MahmoudBasuony/MBSketch/actions/runs/34555393516

Measured evidence is retained in `evidence/windows-34555393516` with provenance.
All 36 captures succeeded with identical input SHA-256 values. Strict bounds
comparison found **0/36 equal**, and **10/36 enclosing** within 1e-6. At a
separate 0.01-unit diagnostic threshold, 30/36 enclose the reference; six cases
still fall short: curve/miter (1.5593 units) and repeated-vertex/bevel (1.1095
units), across all caps. This relaxed diagnostic is not the acceptance threshold.
WPF geometry bounds alone do not prove Flutter's pixels are cropped. No claim of
frame, animation, or full-application equality follows from these measurements.

The red workflow status is intentional: capture succeeded, strict comparison
failed, and the artifact-upload step succeeded. Earlier runs failed because the
harness did not handle a null identity transform, then because Windows checkout
changed LF to CRLF; both were corrected before this accepted-input comparison.

The harness uses SharpVectors **1.8.5**, `FileSvgReader(new WpfDrawingSettings())`
and the `GeometryHelper.ConvertToGeometry` recursion from OpenDoodler. It records
`DrawingGroup.Bounds`, geometric bounds, and default WPF flattened figures.
The adapted recursion is covered by the accompanying original AGPL-3.0 license.
It does not run the whole original application, apply graphic fitting, render
video frames or reproduce camera transforms. Bounds are in document space; flattened figure points retain the separately
recorded `flattenedTransform` matrix.

From the repository root on Windows with .NET 10 SDK:

```powershell
dotnet run --project tool/reference_svg --configuration Release -- tool/reference_svg/cases.json wpf-svg.json
```

On the Flutter machine, from the repository root:

```sh
flutter test tool/reference_svg/flutter_capture_test.dart
python3 tool/reference_svg/compare.py wpf-svg.json artifacts/svg-reference/flutter.json artifacts/svg-reference/comparison.json
```

Use exactly the same `cases.json` for both runs. SHA-256 and unique case IDs are
checked before comparison. Missing captures fail rather than becoming guessed
reference values. A comparison exits nonzero if any painted bounds differ beyond
1e-6; it separately reports whether Flutter bounds enclose the WPF bounds. A
conservative enclosure is **not equality**. Timing lengths and flattened figures
are recorded for further analysis but are not compared by this first report.

Compile check on macOS with the repository's existing .NET 8 SDK:

```sh
artifacts/dotnet-sdk/dotnet build tool/reference_svg -c Release -p:ReferenceTarget=net8.0-windows
```

The capture test writes `artifacts/svg-reference/flutter.json`, which is evidence,
not a shipped asset. This work changes no editor, project or rendering behavior.

## Repeat through GitHub Actions

`.github/workflows/svg-wpf-reference.yml` runs only when test files are pushed to
a `feature/svg-wpf-reference-*` or `fix/svg-wpf-reference-*` branch. It uses read-only repository permissions,
a ten-minute timeout, and uploads results even when strict comparison fails.
Regenerate `flutter-baseline.json` from the Flutter capture before changing the
fixtures; `.gitattributes` preserves input bytes on Windows. No application code
was merged or changed by this remote experiment.

## Settled-renderer follow-up (0.7.36)

Run 34555993965 adds 4x raster bounds (alpha > 16) and actual WPF pen settings.
The returned SharpVectors pens have miter limit 1 for these fixtures, while
Flutter's SVG compiler uses the supplied miter limit and mean axis-scaled stroke
width after transforming contours. Consequently an affine-only bound can miss
Flutter paint: the curve/miter fixture reaches y=163 while its former envelope
ended at 146.6921. The 0.7.36 union includes both pen envelopes without rewriting
source artwork or contour timing. The shared capture is now also a normal suite
regression: test/svg_settled_stroke_bounds_test.dart.

Evidence in evidence/windows-34555993965 retains the original run captures and
separate flutter-after-fix/comparison-after-fix records. Exact WPF bounds equality
is still 0/36, strict enclosure 14/36; three repeated-vertex/bevel shortfalls of
0.30588 remain above the diagnostic 0.01-unit threshold. Actual Flutter pixel
containment succeeds in all 36 fixtures after the fix. This is not raster-image
or full-app equality with WPF. Original evidence is not overwritten.

## Repeated vertices and miter limits: Windows run 34596923312

Evidence: `evidence/windows-34596923312/`. Commit
`9e1471e8ab3d5a278de24e1ef8497dc47f7fab89` executed SharpVectors/WPF on
Windows; capture succeeded. The workflow remains red because the existing
36-case comparison still differs, not because the new capture failed.

`join-cases.json` contains 108 cases: identity/affine transforms, plain/repeated
interior point, three caps, three joins, and requested miter limits 1/4/10.
The identical input SHA is validated before comparing the two renderers.

- WPF changed paint and occupied-pixel bounds in 18 of 54 duplicate-point pairs,
  all bevel joins. With identity transform, the top extends by about 3.205685
  drawing units (3.25 in the 4x occupied-pixel rectangle).
- Flutter changed neither measured bounds in all 54 pairs. Its calculated
  envelopes contained rendered pixels for all 108 cases (0.5-unit raster margin).
- Every captured WPF pen had MiterLimit=1, including SVG inputs requesting 4/10.
  This is measured behavior of this reader/settings/version; its source-level
  cause and the suitability of reproducing it remain unresolved.
- These observations explain the repeated-bevel discrepancy but do not close
  parity. No production rendering behavior was changed to imitate these results.
  Bounds equality is not full-image equality or animated-frame equality.

Normal `flutter test` now includes `svg_repeated_vertex_bounds_test.dart`, which
also asserts duplicate-point stability of paint bounds, occupied-pixel bounds
and timing lengths. Reproduce the evidence analysis with:

```sh
python3 tool/reference_svg/analyze_joins.py \
  tool/reference_svg/evidence/windows-34596923312/wpf-joins.json \
  tool/reference_svg/evidence/windows-34596923312/flutter-joins.json \
  /tmp/join-analysis.json
```

## Primitive stroke correction and curve measurement (0.8.1)

The actual Flutter SVG raster capture failed before the fix for `line-butt`
under matrix(3 .3 -.2 .4 40 60): pixels escaped the calculated upper bound.
`SvgContours` now retains affine primitive bounds and includes the compiler's
settled scalar-pen bounds for undashed lines/rectangles/circles/ellipses.
Exact affine helper behavior and original path/timing calculations remain intact.
36 primitive captures now pass actual-pixel containment, including reflection,
identity and nonuniform scale/shear. This is conservative containment, not a
claim of minimal bounds. Dashed-stroke viewport fallback is unchanged; nine
curve/cap/offset combinations protect it and full path lengths.

Windows run [34604782506](https://github.com/Eng-MahmoudBasuony/MBSketch/actions/runs/34604782506)
(commit d91f0048d95d9da57ab981707adb90ac4e8426f6) captures the identical
36 primitive inputs with WPF. Evidence is under `evidence/windows-34604782506`.
Strict 1e-6 comparison: 9/36 equal bounds, 27/36 enclosing bounds. The other
nine enclosure differences are below 0.01 units; this diagnostic observation
is not used to relax the equality gate. Full pixel/frame parity remains open.

### Why the reference miter limit was 1

Pinned SharpVectors tag v.1.8.5, commit
`3ee118212f942637afbd725041fb842730d4eafb`,
[WpfSvgPaint.cs, GetMiterLimit](https://github.com/ElinamLLC/SharpVectors/blob/3ee118212f942637afbd725041fb842730d4eafb/Source/SharpVectorRenderingWpf/Wpf/WpfSvgPaint.cs#L557):
for a valid explicit attribute, the method returns the requested value only
when requestedLimit/strokeWidth >= 1.8; otherwise it returns 1. Absent attributes
use a separate linecap-dependent branch. This explains why all requests
1/4/10 at width 12 produced 1 in run 34596923312. We have not changed Flutter's
SVG styling to imitate this reference-specific rule.

### Measured flattened length, not assumed equivalence

`compare_geometry.py` applies each recorded WPF flattened transform, includes
closed edges, and compares total polyline length against Flutter's contours.
It validates matching input SHA and case IDs using the bounds comparator.
`evidence/windows-34555993965/geometry-lengths.json` records the original 36
cases: the curve family has WPF length 230.404758625 versus Flutter
230.219924927, delta -0.184833698 (about -0.0802213%). Straight/closed/repeated
fixtures have much smaller floating-point differences. This does not measure
pointwise hand-position error, raster similarity, or timing parity of a full
project. No production tolerance was loosened to accept it.

### Equal arc-length positions (2026-09-11)

`compare_positions.py` now compares 101 document-space positions per contour
against the existing Windows 34555993965 flattened captures. Fresh Flutter
capture and results: `evidence/positions-20260911/`. Input SHA and case IDs
must match; contour/sample count mismatches and nonfinite samples are rejected.
Repeated zero-length edges are skipped without bridging separate contours;
closed edges remain included, as in full hand-tracking geometry.

Across 36 fixtures (3,636 positions), the curve family maximum distance is
0.2026434804 document units (RMS 0.0732956513). The other families have maximum
errors below 0.000016 units. This measures equal arc-length progression against
WPF's flattened approximation, not original animation timing, exact Bezier
error, or pixel/frame parity. No production paths, timing, or styling were
changed. These measurements are a baseline for a flattening fix, not that fix.

```sh
flutter test tool/reference_svg/flutter_capture_test.dart
python3 tool/reference_svg/compare_positions.py \
  tool/reference_svg/evidence/windows-34555993965/wpf.json \
  artifacts/svg-reference/flutter.json artifacts/svg-reference/positions.json
python3 -m unittest discover -s tool/reference_svg -p 'test_*.py'
```

## Dashed circle/ellipse clipping fix (0.8.7)

Actual Flutter raster test failed before the fix on `circle-square-0`: square
end caps escaped the old closed-stroke upper bound. The fix encloses dash caps
using sqrt(2) pen support for square ends and includes both affine and settled
scalar widths. It retains source geometry and timing. Thirty-six captures cover
circle/ellipse, butt/round/square caps, offsets 0/7/19, and identity/affine
transforms. Normal-suite test: `svg_dashed_primitive_bounds_test.dart`.
Evidence: `evidence/dashed-primitives-20260911/flutter.json`.

This closes a demonstrated Flutter pixel-clipping bug. The bounds deliberately
remain conservative; it does not implement exact dash-interval bounds or WPF
bevel semantics. General dashed paths still retain viewport fallback.

### Actual join pixels (2026-09-11)

Windows run `34620300357`, reference commit `e5debfa`, captures complete
1600×1200 RGBA frames at 4× scale. Frames live under a directory named after the
capture output, preventing the primary/join/primitive runs from overwriting
one another. Evidence: `evidence/windows-34620300357/`.

Flutter capture is opt-in to avoid extra PNG I/O in ordinary regression tests:

```sh
flutter test tool/reference_svg/flutter_capture_test.dart \
  --dart-define=SVG_REFERENCE_INPUT=tool/reference_svg/pixel-join-cases.json \
  --dart-define=SVG_REFERENCE_OUTPUT=artifacts/svg-reference/pixel-joins/flutter.json \
  --dart-define=SVG_REFERENCE_FRAMES=true
python3 tool/reference_svg/compare_pixels.py \
  tool/reference_svg/evidence/windows-34620300357/wpf.json \
  tool/reference_svg/evidence/windows-34620300357/flutter.json \
  /tmp/svg-pixels.json
```

The Python pixel tool requires Pillow. It rejects mismatched input hashes, case
IDs, dimensions and escaped frame paths. It measures alpha and a silhouette
threshold of alpha >16, ignoring RGB beneath transparent pixels. It is a
measurement tool, not an automatic full-parity approval. Antialiasing differences
remain included in the measurements; a nonzero cross-renderer count alone does
not establish a geometry bug.

For the four identity/butt/width-12 fixtures, WPF plain versus repeated bevel
changes **607 alpha pixels**, including **555 silhouette pixels**, entirely
inside raster box `[540,173,584,196]`. WPF repeated bevel is pixel-identical to
its miter-limit-1 case. Flutter renders all four with identical alpha. WPF
plain bevel versus Flutter differs at 44 silhouette pixels, whereas WPF miter
or repeated bevel differs at 593. These comparisons isolate an actual join
shape difference, beyond the previously measured bounding rectangles. Counts
are at 4× scale and are specific to these inputs.

**Still open:** reproducing WPF clipped-miter and degenerate-segment joins in
settled and animated rendering together. Changing only analytical bounds would
not fix the measured image difference. No production-renderer or timing change
is made by this capture update; the strict existing bounds comparison still
fails and its tolerance is unchanged.

Validation for this capture update: 237 Flutter tests pass with
`--dart-define=NATIVE_EXPORT_TEST=true`, 17 Python comparator tests pass, and
`flutter analyze`, release synchronization check and `git diff --check` pass.
A plain `flutter test` invocation reaches the existing native video-format test
without its native-export switch and fails with FFmpegKit `MissingPluginException`;
the fully enabled run above executes that export test successfully. This update
changes diagnostic tooling only; no new app release or renderer fix is claimed.

### Straight settled-join correction — 0.8.15+80

`svg_wpf_joins.dart` now builds a positive-winding filled outline for the narrow
supported case: explicit solid open straight paths, butt caps, miter limit 1 or
repeated-vertex bevel, with translation-only transforms and explicit paint.
Ordinary bevel paths are left byte-for-byte unchanged. CSS/inherited paint,
curves, dashes, nontranslation transforms, effects and U-turns retain the existing
renderer. The original saved SVG and animated centerline/timing are untouched;
`ArtworkStore` uses corrected settled bounds and the corrected vector picture
for the shared preview/export renderer. This does not fix animated clipped joins.

Reference behavior is visible in Microsoft's
[DoCorner implementation](https://github.com/dotnet/wpf/blob/main/src/Microsoft.DotNet.Wpf/src/WpfGfx/core/geometry/strokefigure.cpp):
a skipped degenerate segment selects miter with limit 1; an over-limit WPF miter
is clipped at the radius-distance plane. Implementation here computes the
straight polygon geometry independently.

`svg_wpf_join_render_test.dart` compares actual `ArtworkStore` pictures with the
four Windows PNGs, checks normalized dimensions against WPF within 0.00001 units,
checks original SVG and per-stroke timing preservation, and checks unsupported
fallbacks. Evidence is in `evidence/straight-join-fix-20260911/`.
At alpha >16 and 4× scale, the three affected comparisons improve from **593 to
46** silhouette pixels; ordinary bevel stays **44**. The new regression ceiling
is 70 pixels to allow rasterizer edge differences, and is explicitly **not** an
exact parity test. Existing strict bounds comparisons are not relaxed.

### Square and round caps — 0.8.17+82

The supported straight-path join correction now includes explicit square and
round caps. Square ends extend by half the stroke width along the tangent.
Round ends use two tangent-aligned quarter Beziers with the WPF `DoRoundCap`
coefficient `0.5522847498307933984`; substituting a geometric SVG circle produced
an observed 0.001623-unit bounds mismatch and was rejected. Normal bevel with
round caps also uses this endpoint construction; normal butt/square bevel stays
unchanged. The original source and animated stroke lengths remain unchanged.

The two new tests cover four square and four round cases from the retained
`windows-34620300357/wpf-joins.json` capture. All eight compare normalized artwork
dimensions to WPF within **0.00001** units, with the existing **70**-pixel
silhouette-difference ceiling unchanged (4×, alpha >16). Measured square-cap
counts are 51/49/51/51; round-cap counts are 60/58/60/60. PNGs and measurements
are retained in `evidence/square-join-fix-20260911` and
`evidence/round-join-fix-20260911`. These nonzero counts do not prove exact raster
parity. The original four butt-cap regressions and unsupported curve/dash/affine
fallback tests remain in place. Only the old round-cap fallback expectation was
replaced by the new real-image coverage because round caps are now supported.

Still outside this correction: affine transforms, closed paths, curves,
dashed strokes, other miter limits, inherited/CSS paint, U-turns and clipped
joins during animated drawing.

### Explicit miter/width rule — 0.8.18+83

The previously identified SharpVectors 1.8.5 rule is now applied to the supported
straight solid strokes: a finite explicit miter limit >=1 whose ratio to stroke
width is below 1.8 resolves to the unit-limit outline. An explicit limit of 1
remains supported at any positive finite width. Omitted attributes and larger
effective limits retain the existing renderer. The threshold is **strictly**
less than 1.8; regressions retain a ratio exactly equal to 1.8 and a ratio of 4
unchanged. No saved SVG values are rewritten.

`svg_wpf_miter_width_test.dart` verifies all 18 identity miter cases in the
existing Windows capture (width 12, requested limits 1/4/10, three caps and
plain/repeated vertices). It asserts the reference pen actually had limit 1,
checks unchanged stroke lengths/source, dimensions within 0.00001 units, and the
existing 70-pixel silhouette ceiling. Twelve cases extend previous coverage.
Measured residual silhouettes remain 46 pixels for butt, 51 for square, 60 for
round caps; these are not exact pixel matches. Retained corrected frames:
`evidence/miter-width-fix-20260911/`.

This closes the explicit-to-unit-limit branch only. Actual limits above 1,
implicit/default attributes, affine transforms, curves, closed paths, dashes
and animated clipped joins remain outside the supported correction.

### Larger effective miter limits — 0.8.19+84

Windows run **34636983593**, source commit **1fe5499**, captured 18 new
straight-path cases at width 1 and explicit effective limits 2/4/10 across the
three caps and plain/repeated vertices. Full WPF images and baseline input hash
are retained in `evidence/windows-34636983593/`.

The outline now clips at `radius * effectiveLimit`, while a repeated vertex
still forces the WPF unit-limit corner. This handles both a clipped limit-2
corner and a full sharp corner at limits 4/10 for these inputs. Explicit values
still go through the previously measured SharpVectors width rule. Original SVG,
centerlines and timing remain unchanged; implicit attributes and unsupported
geometry remain on the previous renderer.

`svg_wpf_large_miter_test.dart` verifies WPF's actual pen limits, original timing
and dimensions within 0.00001 units. It also renders the same SVG through the
previous uncorrected compiler and compares both results with WPF. Every repeated
vertex and every limit-2 case must **strictly improve** the silhouette count;
the other cases must not get worse. Observed counts range from 99–109 corrected
versus 100–122 baseline. Four already matching cases retain the same count.
The width-12 fixtures' 70-pixel ceiling is unchanged in their existing tests;
it was not suitable as an absolute ceiling for these new width-1 inputs (the
first new case measured 100 corrected vs 108 baseline). Nonzero raster errors
remain explicit, not treated as exact parity. Corrected PNGs and per-case counts:
`evidence/large-miter-fix-20260911/`.

The former large-limit fallback assertions were replaced by this real Windows
coverage. Missing and invalid explicit limits retain dedicated fallback tests.
Remaining scope includes implicit/default limits, affine pens, closed paths,
curves, dashes and animated clipped joins.

### Affine matrix strokes — 0.8.20+85

Supported straight miter/bevel outlines now accept finite nonsingular SVG
`matrix(a b c d e f)` transforms on the path or ancestor groups. Transforming
the filled local outline preserves the full pen ellipse/shear instead of the
compiler's scalar stroke-width approximation. Plain bevel paths are also outlined
when an affine matrix is present; translation-only plain butt/square bevel stays
unchanged. Singular/nonfinite matrices, unsupported transform syntax, unsupported
paint, curves, closed contours and dashes retain their previous rendering path.

`svg_wpf_affine_join_test.dart` compares 12 stored Windows cases from run
34620300357 (the matrix `1.2 .3 -.2 .9 60 30`, width 12, three caps, plain/repeated
vertices and miter/bevel joins). Every silhouette comparison strictly improves:
2586–3077 differing alpha>16 pixels before, 103–119 after, at 4× raster scale.
Normalized dimensions remain within 0.00001 document units of WPF. Moving the
same matrix from the path to a containing group produces byte-identical normalized
raster output in all 12 cases. Original SVG and timing lengths are checked too.
Images and counts: `evidence/affine-join-fix-20260911/`.

These measurements do not establish exact pixel parity, nor validation for every
possible matrix. Matrix sequences and named scale/rotate/skew functions remain
outside this particular preprocessing gate, as do the remaining non-straight
and animated-stroke cases.

### Named transforms and skew units — 0.8.21+86

The straight-outline gate now validates `translate`, `scale`, `rotate`, `skewX`,
`skewY`, `matrix` and lists of those commands, including arity, finite numbers,
complete input consumption and a nonsingular final matrix. Singular scale,
invalid arity, unknown/trailing commands and undefined skew angles retain the
previous fallback. The gate uses the same local compiler transform parser as
settled rendering after validation.

A separate root cause was found in that parser: skew called `tan(angle)` without
converting SVG degrees to radians. The focused test failed before correction:
`skewX(45)` returned 1.6197751905438615 instead of 1. Both skew axes now convert
units, consistent with [SVG's coordinate specification](https://www.w3.org/TR/SVG/coords.html).

Seven independently specified matrices cover scale, rotation, rotation about a
point, positive/negative skew, ordered composition and reflection. Fourteen
fill/stroke comparisons produce byte-identical normalized pictures and matching
stroke timing. These are mathematical/equivalent-transform regressions; no new
Windows capture was performed for these named-transform cases in this release.
Existing actual-Windows matrix/geometry regressions remain part of the suite.

Validation: 248 Flutter tests pass with `NATIVE_EXPORT_TEST=true`, analyzer is
clean. An earlier broad run timed out in the ProRes test and left its test runner
alive; that runner was stopped. All four export tests then passed in isolation,
and the entire unchanged-timeout suite passed in 13 seconds on retry. No export
test or timeout was weakened to obtain the passing result.

### Closed straight contours — 0.8.22+87

Windows run **34647311959**, reference commit **ccb0d1d**, captures 12 new
triangular stroke fixtures: direct Z closure, an interior repeated vertex,
and an explicit return to the start followed by Z, each with miter/bevel and
identity/affine transforms. Evidence: `evidence/windows-34647311959/`.

The straight outline now includes the closing segment and the join at the first
vertex; it suppresses endpoint caps on a closed contour. Returning explicitly
to the first point before Z is not treated as an extra repeated-vertex miter:
the reference demonstrates equivalence to ordinary Z closure. Original stored
SVG, centerline paths and per-stroke timing remain unchanged. Multiple contours
in one path and non-straight commands still retain their existing rendering path.

The new test checks dimensions within 0.00001 units and actual normalized
ArtworkStore pictures against WPF and the previous SVG compiler. Ten cases must
strictly improve; the two ordinary identity bevel cases must not regress.
Observed silhouette differences at 4×/alpha>16 are 78–126 after versus 78–5501
before. A separate pixel test confirms butt/square/round cap choices produce
identical output for a closed contour. Nonzero WPF raster differences remain.
Corrected frames and counts: `evidence/closed-join-fix-20260912/`.

### Multiple straight subpaths — 0.8.23+88

Supported solid straight paths can now contain several independent `M` contours,
including a mix of open and closed contours. Each uses the same outline routine
validated by the earlier Windows fixtures; one unsupported or degenerate contour
retains the entire original SVG path. All outlines share one nonzero fill, so
stroke opacity is applied once even at overlaps. Identical outlines are deduplicated
to avoid duplicate-edge antialiasing differences; original animation paths and
stroke lengths are not deduplicated or modified.

`test/svg_wpf_subpaths_test.dart` verifies exact composition from independent
outlines for butt/round/square caps, transparent gaps, original ArtworkStore stroke
lengths, identical duplicated-contour pixels, overlapping-contour alpha, and atomic
fallback. This is composition/regression coverage using the previously validated
outline implementation, **not a new Windows capture or proof of full WPF parity**.
Curved/dashed contours, default/inherited paint and animated joins remain outside
this correction.

### Expanded engine acceptance — 0.8.24+89

See `../../docs/SVG_PARITY_ACCEPTANCE.md` for the implemented scope, actual
Windows evidence and unclosed qualifications. Reference run 34661193599 contains
104 SVG cases plus four exact-font text cases. Core composed-scene testing lives
in `../reference_scene`; its original timeline engine is retained verbatim.
Do not interpret these tests as full application or pixel-perfect parity.

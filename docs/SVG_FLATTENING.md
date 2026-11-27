# Cubic SVG animation flattening

The cubic C/S path animation uses WPF's hybrid forward-differencing algorithm
at absolute tolerance 0.25, max-axis error norm and minimum step guard 0.001.
Coordinates are transformed before subdivision. Explicit polyline lengths drive
stroke allocation; implicit closing edges remain excluded from that allocation
and included in geometry. Shared contours drive preview and export. Settled SVG
pixels, source SVG, bounds helpers and project duration are unchanged.

Source: .NET Foundation WPF `CBezierFlattener` (MIT; license in
`licenses/WPF-MIT.txt`):
https://github.com/dotnet/wpf/blob/main/src/Microsoft.DotNet.Wpf/src/WpfGfx/core/geometry/bezierflattener.cpp
and constants/ApproxNorm in the same directory's `utils.h`.

The 9 curve fixtures captured on Windows in run 34555993965 now reproduce the
reference polyline through Flutter PathMetric exactly. Explicit double-precision
length agrees within 1e-9. Equal-progress comparison against double-precision
WPF polylines improves max position difference from 0.20264348 to 0.000015815
units (remaining Flutter float path storage/interpolation). The complete 36-case
capture maximum is 0.000016 units. This is tested geometry, not full WPF frames.

Scope: cubic C/S paths, including relative commands through the SVG normalizer.
Paths containing quadratic or arc commands retain the prior conversion; their
SharpVectors conversion needs separate fixtures. Primitive ellipses and text
are also unchanged. Dashed SVG viewport fallback and repeated-bevel reference
paint differences are separate open items. No claim of closing those items.

## Quadratic extension (0.8.5)

Supersedes the quadratic fallback above: Q/T (including relative and mixed
cubic/quadratic paths) now use the same subdivision. Fresh actual Windows
run 34611869420 captured 14 identical SVG inputs on reference branch
`codex/svg-wpf-reference-curves-20260911`, commit `cabdeb2`.
Eight non-arc fixtures match within 0.00003 document units at 101 sampled
positions. Six arc experiments differed by up to 0.016367 units, so production
arc conversion remains unchanged. The candidate capture explicitly includes
experimental arcs and is not represented as production output.

Evidence: `tool/reference_svg/evidence/windows-34611869420/`. The workflow
capture succeeded. Its old bounds comparison uses the earlier input corpus
and fails the SHA check; that mismatch is not a geometry result. The local
position comparison validates the new matching SHA and case identities.

## Arc conversion (0.8.6)

Supersedes the arc fallback above. Added WPF ArcToBezier float32 conversion
before the shared document-space HFD subdivision. Source geometry equations:
https://github.com/dotnet/wpf/blob/main/src/Microsoft.DotNet.Wpf/src/WpfGfx/core/geometry/utils.cpp
(MIT license retained). This handles radius correction, ellipse rotation,
large/sweep choices, absolute/relative commands and exact terminal endpoints.
The SVG normalizer still advances its command state, while its arc cubic output
is replaced for animation only. Settled SVG artwork and original source stay
unchanged. Zero radius uses a line; coincident endpoints keep subsequent geometry.

Against the same six Windows arc fixtures, maximum equal-progress position
error is now 0.00003864 units (previous candidate maximum 0.016367).
All 14 curve fixtures have permanent reference regressions with a 0.0001-unit
float-path allowance. Evidence: `tool/reference_svg/evidence/arc-fix-20260911`.
This is geometric sample agreement, not WPF frame equivalence. Exact dashed
bounds, WPF bevel painting, and primitive/text flattening remain independent.

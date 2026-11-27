# SVG paint and filter compatibility

## Root cause and integration

The editor stores the original SVG in `Graphic.svg`. Import and project reload
both obtain artwork from `ArtworkStore`. `SvgContours` extracts vector animation
paths and stroke lengths; Flutter's `flutter_svg` and the pinned local
`vector_graphics_compiler` produce the settled picture. `DoodleRenderer` uses
that same artwork for the canvas, preview and export frames.

The compiler does not resolve stylesheet classes. In the supplied hook files,
a cream path is followed by the same path with `.ink { fill: none; ... }`.
The unresolved outline acquired SVG's default black fill and covered the cream
path. This was not SourceAlpha being painted in place of SourceGraphic. Filter
primitives were also unsupported, so the shadows were absent independently.

`SvgPaint` now materializes the existing `SvgStyles` cascade for the compiler.
It preserves inherited styles on wrappers instead of baking them into reusable
definitions. Unresolved paints report a diagnostic and use available literal or
inherited paint rather than silently falling back to black.

Unfiltered artwork continues through the existing compiler. For filtered
artwork, compiler-generated vector pictures are composed with Canvas layers.
No bitmap replacement is stored and no fixed-resolution intermediate is made.
Source SVG, animation contours, length distribution, project schema and timing
remain unchanged. Existing viewport fallback prevents fitting away shadow space.

## Supported effect graph

Local `url(#id)` filters support SourceGraphic, SourceAlpha, named results,
implicit previous-result inputs, Gaussian blur (one or two deviations), offset,
alpha component transfer (linear slope/intercept or identity), and ordered merge
nodes. Filter regions support object bounding box and user-space coordinates;
primitive units support both modes. Blur and merge respect linearRGB (default)
or sRGB. Element/group transforms and group opacity are applied after the effect.

An unsupported primitive, transfer type, unresolved input/reference or unsupported
effect combination skips the entire filter and keeps the original SourceGraphic.
Warnings are retained in `Artwork.warnings` and logged with the primitive name.
This prevents a partially evaluated alpha graph from replacing the original.

Clips/masks combined with filters, nested SVG effect composition, individual
primitive subregions and effects inside referenced definitions are not complete
SVG filter coverage. Clip/mask/nested-viewport branches retain the previous SVG
renderer and skip their filters with a diagnostic. This change does not add SVG
marker support or claim pixel-identical rendering of all SVG features.

## Regression evidence

`test/svg_filter_paint_test.dart` includes the two user-supplied SVG fixtures,
exact cream and accent color assertions, alpha-only shadows beyond shape bounds,
intentional black, transparent exterior pixels, CSS specificity, `use` inheritance,
group opacity/transforms, named and implicit filter inputs, unsupported primitive
fallback, and invalid color diagnostics. It checks original stroke lengths and
byte-identical artwork after project graphic serialization. A full project
round trip and PNG sequence export are compared with transparent preview pixels.
Existing SVG, WPF reference, text, editor and native video export tests remain
part of the release gate. PNG output is not an SVG exporter: reimport here means
reopening the project with its original embedded SVG.

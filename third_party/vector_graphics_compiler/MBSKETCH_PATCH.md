# MBSketch patch to vector_graphics_compiler 1.3.0

Vendored from the previously resolved pub.dev package, with its LICENSE intact.
No global pub cache was modified. The root dependency override selects this
copy for Flutter SVG rendering on all platforms.

Changes are limited to `lib/src/geometry/path.dart` and `lib/src/svg/resolver.dart`:
- Pass the parsed stroke-dashoffset to the dasher.
- Normalize signed offsets over the whole pattern (double period for odd lists).
- Restart the phase at each move/subpath.
- Allow zero-length intervals to advance rather than drop the line.
- Invalid/entirely zero intervals retain the solid path instead of looping.

Reference semantics: https://www.w3.org/TR/SVG2/painting.html#StrokeDashing
Regression: test/svg_dash_offset_test.dart renders real SVG pixels, checking
zero, positive, negative and equivalent-period offsets and two subpaths.
It fails with the original 1.3.0 copy. Existing app regressions run unchanged.

Version 0.8.9 additionally inverts cubic arc length for dash cuts, using a
bounded chord/control-polygon length estimate and bisection. Independent dense
Bezier sampling verifies the emitted dash length within 0.001 units on a curved
fixture; raster comparison verifies a nonuniform collinear cubic matches a
straight line. The tighter estimator is restricted to dashing.
Version 0.8.10 moves dash construction into local SVG coordinates before the
affine transform. Exact raster tests compare explicit segments against dashed
paths under identity, scale, shear and reflection, with zero/nonzero offset. Exact bounds and WPF bevel semantics remain independent issues.
When updating upstream, compare these two files and retain the pixel regression
until an upstream version passes without the override.

## SVG skew angle units (0.8.21)

`src/svg/parsers.dart` now converts the `skewX`/`skewY` angle to radians before
calling `tan`, matching the SVG degree-valued transform syntax and the existing
contour parser. Previously skewX(45) produced 1.6197751905438615 instead of 1.
`test/svg_named_transform_test.dart` checks known matrices, composition/pivots,
and byte-identical artwork against explicit matrix equivalents for fills and
strokes. The original license and all other transform behavior are retained.

The existing `parseTransform` function is also exported through the compiler's
public library so the app's validation gate can share the exact parser without
importing a private `src` implementation.

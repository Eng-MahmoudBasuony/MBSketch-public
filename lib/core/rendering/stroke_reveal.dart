import 'dart:math' as math;
import 'dart:ui';

/// Source WPF uses a one-entry dash array [timingLength] and offset
/// timingLength * (1 - progress). Dash lengths are multiples of pen width.
/// Coordinates here are artwork-local; placement scaling cancels on both sides.
Path revealStroke(
  PathMetric metric,
  double timingLength,
  double width,
  double progress,
) {
  final result = Path();
  final dash = timingLength * width;
  if (!dash.isFinite || dash <= 0 || !progress.isFinite) return result;
  final offset = dash * (1 - progress.clamp(0.0, 1.0));
  for (double start = -offset; start < metric.length; start += 2 * dash) {
    final from = math.max(0.0, start);
    final to = math.min(metric.length, start + dash);
    if (to > from) {
      final segment = metric.extractPath(from, to);
      // extractPath always returns an open contour. Preserve the original join
      // only when this dash covers the entire closed figure.
      if (metric.isClosed && from == 0 && to == metric.length) {
        segment.close();
      }
      result.addPath(segment, Offset.zero);
    }
  }
  return result;
}

/// Canvas drawing tools emit a single round-capped centreline. Recognize the
/// original untagged serializer too, so saved annotations need no migration.
bool usesPenAlignedReveal(String? svg) =>
    svg != null &&
    (svg.contains('data-mbsketch-reveal="centerline"') ||
        _legacyCanvasStroke.hasMatch(svg));

final _legacyCanvasStroke = RegExp(
  r'^<svg xmlns="http://www.w3.org/2000/svg" width="[0-9.eE+\-]+" height="[0-9.eE+\-]+" viewBox="[0-9.eE+\- ]+"><path d="[MLQCZ0-9.eE+\- ]+" fill="none" stroke="#[0-9a-f]{6}" stroke-width="[0-9.eE+\-]+" stroke-linecap="round" stroke-linejoin="round"/></svg>$',
);

/// Reveal exactly up to the hand's distance, independent of pen thickness.
Path revealCenterline(
  PathMetric metric,
  double progress, {
  bool reverse = false,
}) {
  final p = progress.clamp(0.0, 1.0);
  final path = reverse
      ? metric.extractPath(metric.length * (1 - p), metric.length)
      : metric.extractPath(0, metric.length * p);
  if (p == 1 && metric.isClosed) path.close();
  return path;
}

/// Read the canvas serializer's ink once when planning, never per frame.
/// Other SVGs retain the project's legacy pen style.
class CenterlineInk {
  const CenterlineInk(this.color, this.width);
  final Color color;
  final double width;
  static CenterlineInk? parse(String? svg) {
    if (!usesPenAlignedReveal(svg)) return null;
    final color = RegExp(r'stroke="#([0-9a-fA-F]{6})"').firstMatch(svg!);
    final width = RegExp(r'stroke-width="([0-9.eE+\-]+)"').firstMatch(svg);
    final value = double.tryParse(width?.group(1) ?? '');
    if (color == null || value == null || !value.isFinite || value <= 0) {
      return null;
    }
    return CenterlineInk(
      Color(0xff000000 | int.parse(color.group(1)!, radix: 16)),
      value,
    );
  }
}

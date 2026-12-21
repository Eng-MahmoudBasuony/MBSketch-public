import 'dart:math' as math;
import 'dart:ui';

/// Prefer an open angle toward unwritten space. The palm may lean further
/// ahead of the pen than back across completed letters. Costs stay continuous
/// so the existing motion solver can trade clearance for a smoother turn.
double writingClearanceCost(
  Offset palm,
  double angle,
  double baseline,
  TextDirection direction,
) {
  if (palm == Offset.zero) return 0;
  final projection = math.cos(palm.direction + angle - baseline);
  final forward = direction == TextDirection.rtl ? -projection : projection;
  final excess = math.max(0.0, math.max(forward - .55, -forward - .15));
  return 3 * excess * excess;
}

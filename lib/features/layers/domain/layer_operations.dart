import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/image_element.dart';
import '../../drawing_order/domain/drawing_order_policy.dart';

enum LayerPlacement { before, after, first, last, position }

enum LayerProperty { delay, duration, width, height, rotation, x, y }

enum LayerAdjustment { set, add }

abstract final class LayerOperations {
  static const timingLimit = 3600.0;

  static Set<String> expandGroups(
    List<Graphic> graphics,
    Set<String> selected,
  ) {
    final groups = {
      for (final g in graphics)
        if (selected.contains(g.id) && g.groupId != null) g.groupId,
    };
    return {
      for (final g in graphics)
        if (selected.contains(g.id) || groups.contains(g.groupId)) g.id,
    };
  }

  static List<String>? move(
    List<Graphic> graphics,
    Set<String> selected,
    LayerPlacement placement, {
    String? reference,
    int? position,
  }) {
    final source = graphics.map((g) => g.id).toList();
    final sourceIds = source.toSet();
    if (!selected.every(sourceIds.contains)) {
      return null;
    }
    final expanded = expandGroups(graphics, selected);
    if (expanded.isEmpty) return null;
    final int gap;
    switch (placement) {
      case LayerPlacement.first:
        gap = 0;
      case LayerPlacement.last:
        gap = source.length;
      case LayerPlacement.position:
        final remaining = source.where((id) => !expanded.contains(id)).toList();
        if (position == null ||
            position < 1 ||
            position > remaining.length + 1) {
          return null;
        }
        gap = position > remaining.length
            ? source.length
            : source.indexOf(remaining[position - 1]);
      case LayerPlacement.before:
      case LayerPlacement.after:
        final index = source.indexOf(reference ?? '');
        if (index < 0 || expanded.contains(reference)) return null;
        gap = index + (placement == LayerPlacement.after ? 1 : 0);
    }
    return DrawingOrderPolicy.moveBlock(source, expanded, gap);
  }

  static double value(Graphic g, LayerProperty property) => switch (property) {
    LayerProperty.delay => g.delay,
    LayerProperty.duration => g.duration,
    LayerProperty.width => g.width,
    LayerProperty.height => g.height,
    LayerProperty.rotation => g.rotation * (180 / math.pi),
    LayerProperty.x => g.x,
    LayerProperty.y => g.y,
  };

  /// Preserves the established per-element geometry/timing rules. Callers
  /// choose the scope explicitly; selection alone never applies a batch edit.
  static Graphic patch(
    Graphic g,
    LayerProperty property,
    double input, {
    LayerAdjustment adjustment = LayerAdjustment.set,
  }) {
    if (!input.isFinite) return g;
    final v = adjustment == LayerAdjustment.add
        ? value(g, property) + input
        : input;
    if (!v.isFinite) return g;
    if (v == value(g, property)) return g;
    final next = switch (property) {
      LayerProperty.delay => g.copyWith(delay: v.clamp(0, timingLimit)),
      LayerProperty.duration => g.copyWith(duration: v.clamp(0, timingLimit)),
      LayerProperty.width => g.copyWith(
        width: math.max(1, v),
        height: ImageElement.of(g) == null
            ? null
            : math.max(1, v) * (g.height / g.width),
      ),
      LayerProperty.height => g.copyWith(
        height: math.max(1, v),
        width: ImageElement.of(g) == null
            ? null
            : math.max(1, v) * (g.width / g.height),
      ),
      LayerProperty.rotation => g.copyWith(rotation: v * (math.pi / 180)),
      LayerProperty.x => g.copyWith(x: v),
      LayerProperty.y => g.copyWith(y: v),
    };
    if (!next.width.isFinite ||
        !next.height.isFinite ||
        !next.rotation.isFinite) {
      return g;
    }
    return value(next, property) == value(g, property) ? g : next;
  }
}

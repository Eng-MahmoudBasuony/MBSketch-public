import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/graphic_transform.dart';
import '../../../core/rendering/timeline.dart';

/// Existing focus defaults and the camera format's supported zoom floor.
abstract final class FocusLimits {
  static const transition = .8, hold = 1.5, padding = .15;
  static const minTransition = .1, maxTransition = 10.0;
  static const maxStart = 86400.0, maxHold = 3600.0, maxPadding = 1.0;
  static const minPaddingPixels = 12.0, minZoom = .01, maxZoom = 3.0;
}

/// Resolves saved IDs without expanding subsequently changed group membership.
class FocusTargets {
  factory FocusTargets(Scene scene, Iterable<String> ids) {
    final lookup = ids.toSet();
    return FocusTargets._(
      scene,
      List.unmodifiable(lookup),
      List.unmodifiable(scene.graphics.where((g) => lookup.contains(g.id))),
    );
  }
  FocusTargets._(this.scene, this.ids, this.present)
    : visible = List.unmodifiable(present.where((g) => g.visible));
  factory FocusTargets.selection(Scene scene, Set<String> selection) {
    final groups = scene.graphics
        .where((g) => selection.contains(g.id) && g.groupId != null)
        .map((g) => g.groupId)
        .toSet();
    return FocusTargets(
      scene,
      scene.graphics
          .where(
            (g) =>
                g.visible &&
                (selection.contains(g.id) || groups.contains(g.groupId)),
          )
          .map((g) => g.id),
    );
  }
  final Scene scene;
  final List<String> ids;
  final List<Graphic> present;
  final List<Graphic> visible;
  int get missingCount => ids.length - present.length;
  int get hiddenCount => present.length - visible.length;
  bool get canRefresh => visible.isNotEmpty;

  Rect get bounds {
    if (!canRefresh) {
      throw const FormatException('Select at least one visible element.');
    }
    Rect? result;
    for (final graphic in visible) {
      if (![
            graphic.x,
            graphic.y,
            graphic.width,
            graphic.height,
            graphic.rotation,
          ].every((v) => v.isFinite) ||
          graphic.width <= 0 ||
          graphic.height <= 0) {
        throw const FormatException(
          'This selection has no valid focus bounds.',
        );
      }
      final next = graphicBounds(graphic);
      result = result == null ? next : result.expandToInclude(next);
    }
    return result!;
  }

  /// An unsaved camera-only settings copy can share compiled artwork, but not
  /// infer new target timing from a scene whose graphics have changed.
  static bool sharesArtwork(Scene scene, ScenePlan plan) {
    if (scene.id != plan.scene.id ||
        scene.graphics.length != plan.scene.graphics.length) {
      return false;
    }
    for (var i = 0; i < scene.graphics.length; i++) {
      if (!identical(scene.graphics[i], plan.scene.graphics[i])) return false;
    }
    return true;
  }

  double defaultStart(ScenePlan? plan) {
    if (plan == null || !identical(plan.scene, scene)) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    final visibleIds = visible.map((g) => g.id).toSet();
    final timings = plan.graphics
        .where((g) => visibleIds.contains(g.graphic.id))
        .toList();
    if (timings.length != visible.length || timings.isEmpty) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    return timings.map((g) => g.start + g.duration).reduce(math.max);
  }
}

/// A captured camera destination; raw bounds permit margin edits without
/// consulting moved/deleted elements. Legacy moves retain their exact framing.
class FocusFraming {
  const FocusFraming(this.center, this.zoom, this.padding, {this.bounds});
  final Offset center;
  final double zoom, padding;
  final Rect? bounds;
  static FocusFraming capture(Rect bounds, Size size, double padding) {
    if (!padding.isFinite ||
        padding < 0 ||
        padding > FocusLimits.maxPadding ||
        ![
          bounds.left,
          bounds.top,
          bounds.width,
          bounds.height,
          size.width,
          size.height,
        ].every((n) => n.isFinite) ||
        bounds.width <= 0 ||
        bounds.height <= 0 ||
        size.width <= 0 ||
        size.height <= 0) {
      throw const FormatException('This selection has no valid focus bounds.');
    }
    final padded = bounds.inflate(
      math.max(
        FocusLimits.minPaddingPixels,
        math.max(bounds.width, bounds.height) * padding,
      ),
    );
    final zoom = math.min(
      size.width / padded.width,
      size.height / padded.height,
    );
    if (zoom < FocusLimits.minZoom) {
      throw const FormatException(
        'Selection exceeds the supported camera framing range.',
      );
    }
    return FocusFraming(
      padded.center,
      math.min(zoom, FocusLimits.maxZoom),
      padding,
      bounds: bounds,
    );
  }

  FocusFraming withPadding(double next, Size size) {
    if (next == padding) return this;
    if (bounds != null) return capture(bounds!, size, next);
    // Old metadata has only the padded destination. Adjust that saved frame,
    // never reconstruct it from current element positions.
    final adjusted = zoom * (1 + 2 * padding) / (1 + 2 * next);
    return FocusFraming(
      center,
      adjusted.clamp(FocusLimits.minZoom, FocusLimits.maxZoom).toDouble(),
      next,
    );
  }

  Map<String, Object> toJson() => {
    'x': center.dx,
    'y': center.dy,
    'zoom': zoom,
    'padding': padding,
    if (bounds != null)
      'bounds': [bounds!.left, bounds!.top, bounds!.right, bounds!.bottom],
  };
  static FocusFraming? fromJson(Object? data) {
    if (data is! Map ||
        ![
          'x',
          'y',
          'zoom',
          'padding',
        ].every((key) => data[key] is num && (data[key] as num).isFinite)) {
      return null;
    }
    final zoom = (data['zoom'] as num).toDouble(),
        padding = (data['padding'] as num).toDouble();
    if (zoom < FocusLimits.minZoom ||
        padding < 0 ||
        padding > FocusLimits.maxPadding) {
      return null;
    }
    Rect? bounds;
    if (data['bounds'] != null) {
      final values = data['bounds'];
      if (values is! List ||
          values.length != 4 ||
          !values.every((v) => v is num && v.isFinite)) {
        return null;
      }
      bounds = Rect.fromLTRB(
        (values[0] as num).toDouble(),
        (values[1] as num).toDouble(),
        (values[2] as num).toDouble(),
        (values[3] as num).toDouble(),
      );
      if (bounds.width <= 0 || bounds.height <= 0) return null;
    }
    return FocusFraming(
      Offset((data['x'] as num).toDouble(), (data['y'] as num).toDouble()),
      zoom,
      padding,
      bounds: bounds,
    );
  }

  bool sameAs(FocusFraming? other) =>
      other != null &&
      center == other.center &&
      zoom == other.zoom &&
      padding == other.padding &&
      bounds == other.bounds;
}

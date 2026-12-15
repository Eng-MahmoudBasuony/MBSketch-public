import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../sync_clearance.dart';
import '../sync_clearance_builder.dart';

/// Derived only from the session's immutable source scene. The store belongs
/// to the editor. Both link analysis and preview use the same coverage masks.
final class SyncSceneArtwork {
  SyncSceneArtwork(this.scene, this.settings, this.store);

  final Scene scene;
  final ProjectSettings settings;
  final ArtworkStore store;
  SyncInkClearance? _coverage;
  Map<String, double>? _costs;

  SyncInkClearance? get coverage => _coverage;
  Map<String, double> get costs => _costs ?? const {};
  double get minimumEntrance =>
      settings.entrance == Entrance.handDrawn ? 0 : .1;

  Future<void> prepareCoverage(bool Function() active) async {
    if (_coverage != null) return;
    final result = await buildSyncInkClearance(scene, store, settings, active);
    if (active()) _coverage = result;
  }

  Future<void> prepareCosts(bool Function() active) async {
    if (_costs != null) return;
    // A cancelled operation must not leave partially populated costs that
    // a later synchronization could mistake for a completed calculation.
    final costs = <String, double>{};
    for (final graphic in scene.graphics.where((g) => g.visible)) {
      final artwork = await store.load(graphic);
      if (!active()) return;
      final scale = math.min(
        graphic.width / artwork.size.width,
        graphic.height / artwork.size.height,
      );
      // Path distance and pen lifts both contribute, regardless of screen area.
      costs[graphic.id] =
          math.sqrt(math.max(0, artwork.length * scale)) / 9 +
          math.sqrt(artwork.metrics.length) / 8;
    }
    _costs = Map.unmodifiable(costs);
  }

  void clear() {
    _coverage = null;
    _costs = null;
  }
}

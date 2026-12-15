import '../../../../core/generation/contracts/reference_image_ai.dart';
import '../../../../core/generation/contracts/studio_ai.dart';

/// Owns the services acquired for an artwork workflow. Completion needs a
/// planner only to choose its model; separation borrows it for later analysis.
class ArtworkGenerationSession {
  ArtworkGenerationSession._(this.model, this.images, this.planner);
  final String model;
  final ReferenceImageAi images;
  final StudioAi? planner;
  Future<void>? _closing;

  static Future<ArtworkGenerationSession> open({
    required Future<StudioAi> Function() openPlanner,
    required Future<String?> Function() readPreferredModel,
    required Future<ReferenceImageAi> Function() openImages,
    required bool retainPlanner,
  }) async {
    StudioAi? planner;
    ReferenceImageAi? images;
    try {
      planner = await openPlanner();
      final connection = await planner.connect();
      final preferred = await readPreferredModel();
      final model = connection.models.contains(preferred)
          ? preferred!
          : connection.model;
      if (!retainPlanner) {
        final completedPlanner = planner;
        planner = null;
        await completedPlanner.close();
      }
      images = await openImages();
      return ArtworkGenerationSession._(model, images, planner);
    } catch (_) {
      try {
        await images?.close();
      } finally {
        await planner?.close();
      }
      rethrow;
    }
  }

  /// Every owner is attempted even when a preceding close reports a failure.
  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    try {
      await images.close();
    } finally {
      await planner?.close();
    }
  }
}

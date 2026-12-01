import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import 'snapshot_brand.dart';

/// Immutable selection of the board at the instant the user presses capture.
class SceneSnapshot {
  const SceneSnapshot({required this.plan, required this.time, this.sceneId});
  final ProjectPlan plan;
  final double time;

  /// Null captures playback; otherwise captures the complete editing scene.
  final String? sceneId;

  Size get outputSize {
    final size = plan.project.settings.size;
    final configured = plan.project.settings.outputSize;
    final longest = math.max(
      3840.0,
      math.max(configured.width, configured.height),
    );
    final scale = longest / math.max(size.width, size.height);
    return Size(
      (size.width * scale).roundToDouble(),
      (size.height * scale).roundToDouble(),
    );
  }

  Future<Uint8List> png(DoodleRenderer renderer) async {
    final size = outputSize;
    final scene = sceneId == null
        ? null
        : plan.segments.where((s) => s.plan.scene.id == sceneId).firstOrNull;
    if (sceneId != null && scene == null) {
      throw StateError('Snapshot scene is unavailable');
    }
    final settings = plan.project.settings;
    final captureSettings = settings.copyWith(showBrand: false);
    final capturePlan = ProjectPlan(
      plan.project.copyWith(settings: captureSettings),
      plan.segments,
      plan.duration,
    );
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.save();
    if (sceneId == null) {
      renderer.paintProject(
        canvas,
        size,
        capturePlan,
        time,
        hideHand: true,
        usePreviewCache: false,
      );
    } else {
      final source = plan.project.settings.size;
      canvas.scale(size.width / source.width, size.height / source.height);
      canvas.clipRect(Offset.zero & source);
      renderer.paintScene(
        canvas,
        captureSettings,
        scene!.plan,
        0,
        editing: true,
        showHand: false,
        usePreviewCache: false,
      );
    }
    canvas.restore();
    if (settings.showBrand) {
      await SnapshotBrand.paint(canvas, size, settings.brandCorner);
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        size.width.round(),
        size.height.round(),
      );
      try {
        final data = await image.toByteData(format: ImageByteFormat.png);
        if (data == null) throw StateError('Unable to encode PNG');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

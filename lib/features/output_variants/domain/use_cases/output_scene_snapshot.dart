import 'dart:typed_data';
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';

/// Low-resolution analysis image, not a saved artwork asset or export.
class OutputSceneSnapshot {
  const OutputSceneSnapshot(this.art);
  final ArtworkStore art;
  Future<Uint8List> capture(DoodleProject project, int index) async {
    final scene = await ScenePlan.build(
      project.scenes[index],
      project.settings,
      art,
    );
    final recorder = PictureRecorder();
    // One recorder owns the captured picture.
    final target = Canvas(recorder), size = project.settings.size;
    const analysisLongestEdge = 1024.0;
    final scale = analysisLongestEdge / size.longestSide;
    target.scale(scale);
    target.clipRect(Offset.zero & size);
    DoodleRenderer(art).paintScene(
      target,
      project.settings,
      scene,
      0,
      editing: true,
      showHand: false,
      usePreviewCache: false,
    );
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (size.width * scale).round(),
        (size.height * scale).round(),
      );
      try {
        final bytes = await image.toByteData(format: ImageByteFormat.png);
        return bytes!.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

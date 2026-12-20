import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import '../../../../core/rendering/export_timeline.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';

/// Read an exact export sample without seeking the editor or persisting files.
final class ReviewImages {
  ReviewImages(this.renderer, this.plan);
  final DoodleRenderer renderer;
  final ProjectPlan plan;
  late final _samples = exportSamples(plan);

  Future<String> png(
    int frame,
    bool Function() current, {
    int edge = 768,
  }) async {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final sample = _samples[frame];
    final size = plan.project.settings.size;
    final image = await renderer.frame(
      plan,
      sample.time,
      scale: edge / max(size.width, size.height),
      exportSample: sample,
      hideHand: sample.hideHand,
    );
    try {
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      if (bytes == null) throw const EditFailure('RENDER_FAILED');
      return base64Encode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  }
}

import 'dart:typed_data';
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/grip_footprint.dart';
import '../../../../core/rendering/grip_track.dart';
import '../../../../core/rendering/hand_clearance.dart';
import '../../../../core/rendering/hand_contact.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';

Scene? protectInk(Scene scene) {
  if (scene.graphics.any((g) => g.locked)) return null;
  const keys = [handClearanceKey, gripTrackKey, handContactKey];
  if (keys.every((k) => scene.sourceJson[k] == true)) return null;
  return scene.copyWith(
    sourceJson: {...scene.sourceJson, for (final key in keys) key: true},
  );
}

/// Compare actual hand-on and hand-off renders on the reported layer's
/// opaque pixels. An empty mask or a tiny difference is inconclusive.
Future<bool> reducedOcclusion(
  ScenePlan before,
  ScenePlan after,
  int layer,
  double time,
  ArtworkStore store,
  ProjectSettings settings,
  bool Function() current,
) async {
  if (settings.hand == 4 || gripShape(store, settings) == null) return false;
  final size = settings.size;
  final scale = 384 / size.longestSide;
  final renderer = DoodleRenderer(store);

  Future<Uint8List> raster(void Function(Canvas) draw) async {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final recorder = PictureRecorder();
    draw(Canvas(recorder)..scale(scale));
    final picture = recorder.endRecording();
    Image? image;
    try {
      image = await picture.toImage(
        (size.width * scale).ceil(),
        (size.height * scale).ceil(),
      );
      final data = await image.toByteData();
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      return data == null ? Uint8List(0) : Uint8List.sublistView(data);
    } finally {
      picture.dispose();
      image?.dispose();
    }
  }

  final mask = await raster((canvas) {
    final camera = before.cameraTimeline.resolve(size, time);
    canvas.translate(camera.translate.dx, camera.translate.dy);
    canvas.scale(camera.scale);
    renderer.paintInk(
      canvas,
      settings,
      [before.graphics[layer]],
      time,
      showHand: false,
      usePreviewCache: false,
    );
  });
  if (mask.isEmpty) return false;
  Future<Uint8List> frame(ScenePlan plan, bool hand) => raster(
    (canvas) => renderer.paintScene(
      canvas,
      settings,
      plan,
      time,
      showHand: hand,
      usePreviewCache: false,
    ),
  );
  final clean = await frame(before, false);
  final original = await frame(before, true);
  final candidate = await frame(after, true);
  if ([clean, original, candidate].any((v) => v.length != mask.length)) {
    return false;
  }

  int interference(Uint8List frame) {
    var error = 0;
    for (var i = 0; i < mask.length; i += 4) {
      if (mask[i + 3] < 160) continue;
      for (var c = i; c < i + 3; c++) {
        error += (frame[c] - clean[c]).abs();
      }
    }
    return error;
  }

  final baseline = interference(original);
  return baseline >= 8 * 255 && interference(candidate) <= baseline * .75;
}

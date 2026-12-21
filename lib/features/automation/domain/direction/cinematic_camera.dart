import 'dart:math';
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'focus_cue.dart';
import 'detail_frame.dart';
import '../../../../core/rendering/hand_clearance.dart';
import '../../../../core/rendering/hand_contact.dart';
import '../../../../core/rendering/hand_silhouette.dart';
import '../../../../core/rendering/grip_track.dart';
import '../../../../core/rendering/contour_ink.dart' show strokeLiftKey;
import '../../../../core/rendering/wrist_motion.dart' show naturalHandKey;

import 'semantic_scene_graph.dart';

part 'story_camera.dart';

/// Constrain the peak to the intersection of valid canvas and content
/// viewports. The renderer interpolates scale and translation together,
/// so both transitions retain the same framing guarantees.
List<CameraMove> focusMoves(
  Size canvas,
  Rect content,
  FocusCue cue,
  SceneAudioClip clip, {
  double drawingEnd = double.infinity,
}) {
  final end = min(clip.start + clip.duration, drawingEnd);
  final available = end - clip.start;
  final safe = content.inflate(
    canvas.shortestSide * (cue.priority >= 4 ? .016 : .022),
  );
  final zoom = min(
    1.0 + min(0.55, cue.priority * .135),
    min(canvas.width / safe.width, canvas.height / safe.height),
  );
  if (zoom < 1.025 ||
      available < 2.4 ||
      !(Offset.zero & canvas).contains(safe.topLeft) ||
      safe.right > canvas.width ||
      safe.bottom > canvas.height) {
    return [];
  }
  final center = canvas.center(Offset.zero);
  final half = center / zoom;
  double axis(double aim, double radius, double length, double lo, double hi) {
    final start = max(radius, hi - radius);
    final end = min(length - radius, lo + radius);
    return start > end ? (start + end) / 2 : aim.clamp(start, end).toDouble();
  }

  final target = Offset(
    axis(cue.target.dx, half.dx, canvas.width, safe.left, safe.right),
    axis(
      zoom > 1.2 && safe.top > 0 && safe.top < canvas.height * .22
          ? safe.top + half.dy
          : cue.target.dy,
      half.dy,
      canvas.height,
      safe.top,
      safe.bottom,
    ),
  );
  final duration = min(1.6, available * .32);

  CameraMove move(double start, Offset a, Offset b, double from, double to) =>
      CameraMove(
        start: start,
        end: start + duration,
        fromX: a.dx,
        fromY: a.dy,
        toX: b.dx,
        toY: b.dy,
        fromZoom: from,
        toZoom: to,
        ease: CameraEase.easeInOut,
      );
  return [
    move(clip.start, center, target, 1, zoom),
    move(end - duration, target, center, zoom, 1),
  ];
}

DoodleProject directCamera(
  DoodleProject board,
  VideoScript script,
  List<Map<String, Object>> plan, {
  Map<int, SemanticSceneGraph> graphs = const {},
}) {
  final scenes = [...board.scenes];
  for (final (i, scene) in scenes.indexed) {
    final lines = script.scenes[i];
    if (scene.cameras.isNotEmpty ||
        scene.audioClips.length != lines.length ||
        scene.graphics.isEmpty) {
      continue;
    }
    scenes[i] = scene.copyWith(
      sourceJson: {
        ...scene.sourceJson,
        handClearanceKey: true,
        gripTrackKey: true,
        pixelGripKey: true,
        handContactKey: true,
        silhouetteKey: true,
        predictiveGripKey: true,
        naturalHandKey: true,
        strokeLiftKey: true,
      },
    );
    final moves = _planShots(
      board.settings.size,
      scene,
      lines,
      i,
      plan,
      graphs[i] ?? SemanticSceneGraph.connected(scene.graphics),
    );
    if (moves.isNotEmpty) scenes[i] = scenes[i].copyWith(cameras: moves);
  }
  return board.copyWith(scenes: scenes);
}

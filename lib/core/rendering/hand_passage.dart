import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/board_action.dart';
import 'grip_track.dart';
import 'hand_framing.dart';
import 'ink_hand_painter.dart';
import 'natural_lift.dart';
import 'scene_wrist.dart';
import 'timeline.dart';

/// An airborne pose borrows the adjoining stroke's grip and wrist orientation.
/// Only unused lead-in and hold time are available. Never advance the ink.
typedef HandPassage = ({InkHandPose pose, double contactTime, double turn});

HandPassage? handPassage(
  ScenePlan scene,
  GripTrack track,
  Rect viewport,
  double time,
  double fps, {
  HandFraming? framing,
}) {
  final layers = scene.graphics;
  if (layers.isEmpty || time < 0 || time >= scene.duration) return null;
  final entering = time < layers.first.start;
  final layer = entering ? layers.first : layers.last;
  final boundary = entering ? layer.start : layer.playbackEnd;
  final elapsed = entering ? boundary - time : time - boundary;
  final available = entering ? boundary : scene.duration - boundary;
  if (elapsed < 0 || elapsed >= .42 || available * fps < 3) return null;
  final motion = layer.motion;
  if (motion == null ||
      layer.duration <= 0 ||
      layer.graphic.preDrawn ||
      layer.exit != null ||
      layer.artwork.isRaster ||
      layer.graphic.route != null) {
    return null;
  }

  final contactTime = entering ? boundary : boundary - 1e-9;
  final anchor = boardTip(layer, motion.at(entering ? 0 : 1));
  final camera = scene.cameraTimeline.resolve(track.size, contactTime);
  final view = framing?.camera(camera, contactTime) ?? camera;
  final frame = (-view.translate / view.scale) & (track.size / view.scale);
  if (!frame.contains(anchor)) return null;
  final scale =
      framing?.scaleAt(contactTime) ??
      layer.handScale(layer.artwork.writing == null ? 1 : .55);
  final radius = track.shape.radius * scale * gripScale;
  // Plan in screen coordinates so a moving camera cannot pull the hand back.
  final screen = (anchor - frame.topLeft) * (track.size.width / frame.width);
  final travel = _passageVector(screen, track.size, radius, entering);
  final seconds = math.min(
    available,
    (.14 + travel.distance / 2200).clamp(.18, .42),
  );
  if (elapsed >= seconds) return null;
  // On long approaches ease across the edge too, so a short lead-in
  // doesn't put the entire palm on screen in a single frame.
  final reach = (travel.distance / radius - 3).clamp(0.0, 2.0);
  final cruise = entering ? .72 + .12 * reach : .72;
  final phase =
      transferProgress(cruise * elapsed / seconds) / transferProgress(cruise);
  final lift = liftArch(phase);
  // Keep the retreat inside its horizontal clearance until the tip is
  // below the board. Otherwise it can briefly reappear at a corner.
  final clearance = (track.size.width - screen.dx - travel.dx) / radius;
  final curve = entering
      ? const Offset(0, 1)
      : Offset(clearance.clamp(0.0, 1.0), 0);
  final path = travel * phase + curve * (radius * .62 * lift);
  final point =
      viewport.topLeft + (screen + path) * (viewport.width / track.size.width);
  final pose = InkHandPose.animated(
    point,
    scale * (1 + .04 * lift),
    layers.handAt(contactTime),
  );
  // Unwind the wrist towards vertical while passing the edge.
  return (
    pose: pose,
    contactTime: contactTime,
    turn: -track.angleAt(contactTime).clamp(-.42, .42) * phase,
  );
}

Offset _passageVector(Offset tip, Size size, double radius, bool entering) {
  final right = size.width - tip.dx;
  final bottom = size.height - tip.dy;
  if (entering && right < bottom + radius) {
    return Offset(right + radius * .7, radius * 1.25);
  }
  return Offset(math.min(radius * 1.4, right * .65), bottom + radius * .4);
}

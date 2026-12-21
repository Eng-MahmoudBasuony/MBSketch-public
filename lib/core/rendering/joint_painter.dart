import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

import 'hand_rig.dart';
import 'tap_clearance.dart';
import 'wrist_motion.dart';

/// Draw the original texture once, in the same calibrated hand rectangle.
void paintJoints(
  Canvas canvas,
  Image image,
  Rect target,
  JointPose? pose,
  HandRig rig, {
  double grip = 0,
}) {
  final base = pose == null ? rig.coordinates : rig.positions(pose);
  final mesh = Vertices.raw(
    VertexMode.triangles,
    grip > 0 ? WritingGrip.positions(rig, base, grip) : base,
    textureCoordinates: rig.coordinates,
    indices: rig.triangles,
  );
  final shader = ImageShader(
    image,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.medium,
  );
  canvas.save();
  try {
    canvas.translate(target.left, target.top);
    canvas.scale(target.width / image.width, target.height / image.height);
    final tip = rig.profile.writingTip;
    if (grip > 0 && tip != Offset.zero) {
      canvas.translate(-tip.dx * grip, -tip.dy * grip);
    }
    canvas.drawVertices(mesh, BlendMode.srcOver, Paint()..shader = shader);
  } finally {
    canvas.restore();
    mesh.dispose();
    shader.dispose();
  }
}

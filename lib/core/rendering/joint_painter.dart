import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

import 'hand_rig.dart';
import 'wrist_motion.dart';

/// Draw the original texture once, in the same calibrated hand rectangle.
void paintJoints(
  Canvas canvas,
  Image image,
  Rect target,
  JointPose pose,
  HandRig rig,
) {
  final mesh = Vertices.raw(
    VertexMode.triangles,
    rig.positions(pose),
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
    canvas.drawVertices(mesh, BlendMode.srcOver, Paint()..shader = shader);
  } finally {
    canvas.restore();
    mesh.dispose();
    shader.dispose();
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;

import 'package:flutter/services.dart';

import '../../../core/document/domain/custom_hand_placement.dart';
import '../../../core/document/domain/grip_landmarks.dart';
import 'finger_observations.dart';
import 'grip_detector.dart';
import 'hand_silhouette.dart';
import 'pen_axis.dart';
import 'pose_refinement.dart';

final class CustomHandCalibration {
  static const _channel = MethodChannel('mbsketch/hand-landmarks');

  static Future<CustomHandPlacement> fromEncoded(String encoded) async {
    try {
      return await detect(base64Decode(encoded));
    } on FormatException {
      return CustomHandPlacement.legacy;
    }
  }

  static Future<CustomHandPlacement> detect(Uint8List bytes) async {
    try {
      final image = await HandSilhouette.read(bytes);
      if (image == null) return CustomHandPlacement.legacy;
      final pen = await compute(_pen, image);
      if (pen == null) return CustomHandPlacement.legacy;
      final joints =
          await _vision(bytes, image, pen) ??
          GripDetector(image, pen).estimate();
      return CustomHandPlacement(
        tipX: pen.tip.dx / image.size.width,
        tipY: pen.tip.dy / image.size.height,
        scale: 1,
        landmarks: joints,
      );
    } on Exception {
      return CustomHandPlacement.legacy;
    }
  }

  static PenAxis? _pen(HandSilhouette image) => PenDetector(image).detect();

  static Future<GripLandmarks?> _vision(
    Uint8List bytes,
    HandSilhouette image,
    PenAxis pen,
  ) async {
    try {
      final points = await _channel.invokeMapMethod<String, Object?>(
        'detect',
        bytes,
      );
      if (points == null) return null;
      final observations = FingerObservations(points);
      final pose = readLandmarks({
        ...observations.complete(),
        'vision': true,
        'size': [image.size.width, image.size.height],
        'cap': [pen.cap.dx, pen.cap.dy],
        'radius': pen.radius,
      });
      if (pose == null) return null;
      return PoseRefinement(image, pen).resolve(pose, observations.indexDip);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

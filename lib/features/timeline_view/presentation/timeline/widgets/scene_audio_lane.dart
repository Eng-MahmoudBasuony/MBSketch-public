import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/audio_timeline.dart';

/// Both timeline layouts use identical scene-local placement geometry.
Widget sceneAudioLane(
  Scene scene,
  double duration,
  Widget Function(SceneAudioClip, AudioRegion) buildBand,
) => LayoutBuilder(
  builder: (context, constraints) => ClipRect(
    child: Stack(
      children: [
        for (final clip in scene.audioClips)
          if (duration > 0 && clip.start < duration)
            _positionClip(clip, duration, constraints.maxWidth, buildBand),
      ],
    ),
  ),
);

Widget _positionClip(
  SceneAudioClip clip,
  double duration,
  double width,
  Widget Function(SceneAudioClip, AudioRegion) buildBand,
) {
  final remaining = duration - clip.start;
  final visible = clip.sourceDuration > 0
      ? math.min(clip.duration, remaining)
      : remaining;
  return Positioned(
    left: width * clip.start / duration,
    top: 0,
    bottom: 0,
    width: width * visible / duration,
    child: buildBand(clip, AudioRegion(clip.clip, start: 0, duration: visible)),
  );
}

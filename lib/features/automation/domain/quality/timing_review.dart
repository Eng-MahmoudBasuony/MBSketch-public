part of 'video_review.dart';

extension _TimingReview on _SceneReview {
  void timing() {
    final clips = plan.scene.audioClips;
    final tolerance = 1 / fps;
    var lastEnd = 0.0;
    for (final (i, clip) in clips.indexed) {
      if (clip.start < lastEnd - tolerance) {
        flag('timing', 'overlappingSpeech', clip.start, clip: i);
      }
      final end = clip.start + clip.duration;
      if (end > plan.duration + tolerance) {
        flag('timing', 'truncatedSpeech', plan.duration, clip: i);
      }
      lastEnd = math.max(lastEnd, end);
    }
    for (final (i, layer) in plan.graphics.indexed) {
      if (layer.graphic.staticCarry) continue;
      final clock = layer.voiceClock;
      if ((clock?.active ?? layer.duration) < 2 / fps - 1e-8) {
        flag('timing', 'shortReveal', layer.start, layer: i);
      }
      if (clips.isEmpty) continue;
      if (clock == null) {
        flag('timing', 'missingSpeechClock', layer.start, layer: i);
        continue;
      }
      if (!clips.any(
        (c) =>
            layer.start >= c.start - tolerance &&
            layer.start + layer.duration <= c.start + c.duration + tolerance,
      )) {
        flag('timing', 'outsideSpeechClip', layer.start, layer: i);
      }
    }
  }
}

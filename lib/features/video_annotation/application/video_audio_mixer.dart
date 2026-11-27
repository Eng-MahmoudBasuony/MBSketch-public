import 'video_audio_plan.dart';

/// Prepared files outlive analysis jobs and remain owned by the media session
/// until native playback releases them. They are never owned by the document.
abstract interface class PreparedVideoAudio {
  String get path;
  Future<void> close();
}

abstract interface class VideoAudioMixPreparation {
  Future<PreparedVideoAudio> get result;
  void cancel();
}

abstract interface class VideoAudioMixer {
  VideoAudioMixPreparation prepare(VideoAudioPlan plan);
}

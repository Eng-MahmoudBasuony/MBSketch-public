part of 'scene_audio_cubit.dart';

class SceneAudioState {
  SceneAudioState({
    required List<SceneAudioClip> clips,
    required this.sequential,
    this.busy = false,
    this.error,
    List<String> failed = const [],
  }) : clips = List.unmodifiable(clips),
       failed = List.unmodifiable(failed);
  final List<SceneAudioClip> clips;
  final bool sequential, busy;
  final String? error;
  final List<String> failed;
  double get end => clips.fold<double>(
    0,
    (end, c) => end > c.start + c.duration ? end : c.start + c.duration,
  );
  bool exceedsScene(double duration) => end > duration + 1e-6;
}

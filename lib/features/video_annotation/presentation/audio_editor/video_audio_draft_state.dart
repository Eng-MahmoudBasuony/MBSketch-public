part of 'video_audio_draft_cubit.dart';

class VideoAudioDraftState {
  VideoAudioDraftState({
    required Iterable<VideoAudioPlacement> audio,
    required this.originalVolume,
    this.busy = false,
    this.error,
  }) : audio = List.unmodifiable(audio);
  final List<VideoAudioPlacement> audio;
  final double originalVolume;
  final bool busy;
  final String? error;
}

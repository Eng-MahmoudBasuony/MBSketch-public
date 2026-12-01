part of 'audio_trim_cubit.dart';

class AudioTrimState {
  const AudioTrimState({
    required this.start,
    required this.end,
    required this.position,
    this.playing = false,
    this.busy = false,
    this.error,
  });
  final double start, end, position;
  final bool playing, busy;
  final String? error;
  bool valid(double duration) =>
      start.isFinite &&
      end.isFinite &&
      start >= 0 &&
      end <= duration &&
      end > start;
}

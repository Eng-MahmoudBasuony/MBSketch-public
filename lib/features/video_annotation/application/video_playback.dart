import '../domain/video_source.dart';

sealed class VideoPlaybackEvent {
  const VideoPlaybackEvent();
}

class VideoPlaybackEnded extends VideoPlaybackEvent {
  const VideoPlaybackEnded();
}

class PresentedVideoFrame extends VideoPlaybackEvent {
  PresentedVideoFrame({
    required this.serial,
    required this.presentationTime,
    required this.clockTime,
    required this.width,
    required this.height,
  }) {
    if (serial < 0 ||
        presentationTime.isNegative ||
        width <= 0 ||
        height <= 0) {
      throw ArgumentError('Invalid displayed video frame.');
    }
  }
  final int serial, width, height;
  final Duration presentationTime, clockTime;
}

class VideoPlaybackSurface {
  VideoPlaybackSurface(this.textureId) {
    if (textureId <= 0) throw ArgumentError('Invalid native texture identity.');
  }
  final int textureId;
}

/// External native playback boundary. A route owns the player and closes it;
/// consumers of its frame stream borrow it and dispose only subscriptions.
abstract interface class VideoPlayback {
  Stream<VideoPlaybackEvent> get events;
  Future<VideoPlaybackSurface> prepare(
    VideoSource source, {
    String? preparedAudioPath,
  });
  Future<PresentedVideoFrame> seek(SourceFrameTime sourceTime);
  Future<void> play();

  /// Native players return the stopped image/clock snapshot. Null retains the
  /// last accepted packet for backends that cannot provide a newer snapshot.
  Future<PresentedVideoFrame?> pause();
  Future<void> setVolume(double volume);
  Future<void> close();
}

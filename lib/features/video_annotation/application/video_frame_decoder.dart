import 'dart:typed_data';

import '../domain/video_source.dart';

class DecodedVideoFrame {
  DecodedVideoFrame({
    required this.time,
    required this.width,
    required this.height,
    required Uint8List rgba,
  }) : rgba = rgba.asUnmodifiableView();
  final SourceFrameTime time;
  final int width, height;
  final Uint8List rgba;
}

/// External decoding boundary. One reader owns one sequential export lifetime;
/// timestamps must belong to the inspected source, and close cancels its work.
abstract interface class VideoFrameDecoder {
  Future<VideoFrameReading> open(VideoSource source);
}

abstract interface class VideoFrameReading {
  Future<DecodedVideoFrame> read(SourceFrameTime time);
  Future<void> close();
}

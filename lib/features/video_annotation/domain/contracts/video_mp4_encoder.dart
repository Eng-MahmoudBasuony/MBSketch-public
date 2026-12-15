import 'dart:typed_data';

import '../../../../core/media/export_cancellation.dart';
import '../export/video_export_schedule.dart';

abstract interface class EncodedVideo {
  String get path;
  Future<void> close();
}

/// Encoder owns unpublished output. Prepared PCM is borrowed until completion;
/// successful ownership transfers to the caller, failure releases staging.
abstract interface class VideoMp4Encoder {
  Future<EncodedVideo> encode({
    required VideoExportSchedule schedule,
    required Stream<Uint8List> frames,
    required ExportCancellation cancellation,
    String? preparedAudioPath,
    int audioChannels = 2,
  });
}

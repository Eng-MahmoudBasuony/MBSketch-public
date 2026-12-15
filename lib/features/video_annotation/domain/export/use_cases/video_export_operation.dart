import '../../../../../core/media/export_cancellation.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../audio/video_audio_mixer.dart';
import '../../audio/video_audio_plan.dart';
import '../../contracts/video_frame_decoder.dart';
import '../../contracts/video_inspector.dart';
import '../../contracts/video_mp4_encoder.dart';
import '../../video_annotation_document.dart';
import '../../video_drawing_audio_windows.dart';
import '../../video_ink_plan.dart';
import '../../video_ink_renderer.dart';
import '../video_export_frames.dart';
import '../video_export_schedule.dart';
import '../video_export_work.dart';

/// One export owns its preparation, native work and unpublished media. External
/// services are borrowed. The immutable document snapshot cannot change while
/// encoding; original files are revalidated before and after reading them.
class VideoExportOperation implements VideoExportWork {
  VideoExportOperation({
    required this.document,
    required this.inspector,
    required this.decoder,
    required this.mixer,
    required this.encoder,
    this.onProgress,
  }) {
    result = _run();
  }
  final VideoAnnotationDocument document;
  final VideoInspector inspector;
  final VideoFrameDecoder decoder;
  final VideoAudioMixer mixer;
  final VideoMp4Encoder encoder;
  final void Function(int completed, int total)? onProgress;
  final _cancellation = ExportCancellation();
  VideoInspection? _inspection;
  VideoAudioMixPreparation? _mix;
  @override
  late final Future<EncodedVideo> result;

  @override
  void cancel() {
    _cancellation.cancel();
    _inspection?.cancel();
    _mix?.cancel();
  }

  Future<void> _verifySource() async {
    final operation = inspector.inspect(document.source.path);
    _inspection = operation;
    try {
      final inspected = await operation.result;
      _cancellation.check();
      if (!document.source.sameContent(inspected)) {
        throw StateError('Source video changed before export completed.');
      }
    } finally {
      if (identical(_inspection, operation)) _inspection = null;
    }
  }

  Future<EncodedVideo> _run() async {
    final artwork = ArtworkStore();
    PreparedVideoAudio? audio;
    EncodedVideo? encoded;
    var transferred = false;
    try {
      _cancellation.check();
      if (document.annotationConflicts.isNotEmpty ||
          document.audioOverflows.isNotEmpty ||
          document.incompatibleTargets.isNotEmpty) {
        throw StateError(
          'Review video annotation and audio conflicts before export.',
        );
      }
      await _verifySource();
      await artwork.loadHands();
      _cancellation.check();
      final ink = await VideoInkPlan.prepare(
        document,
        artwork,
        isCurrent: () => !_cancellation.cancelled,
      );
      final audioPlan = VideoAudioPlan.prepare(
        document,
        drawingWindows: document.audio.any((a) => a.clip.drawingOnly)
            ? videoDrawingAudioWindows(ink)
            : null,
      );
      if (audioPlan.inputs.isNotEmpty) {
        final operation = mixer.prepare(audioPlan);
        _mix = operation;
        audio = await operation.result;
        _mix = null;
      }
      _cancellation.check();
      final schedule = VideoExportSchedule(
        document.source,
        document.drawingSettings.videoRate,
      );
      final frames = VideoExportFrames(
        decoder: decoder,
        renderer: VideoInkRenderer(DoodleRenderer(artwork)),
      );
      encoded = await encoder.encode(
        schedule: schedule,
        frames: frames.render(
          schedule: schedule,
          ink: ink,
          cancellation: _cancellation,
          onProgress: onProgress,
        ),
        cancellation: _cancellation,
        preparedAudioPath: audio?.path,
        audioChannels: document.drawingSettings.audioChannels,
      );
      await _verifySource();
      _cancellation.check();
      // Preparation teardown is part of success. If it fails, the encoded
      // result is still unpublished and must not leak without an owner.
      await audio?.close();
      audio = null;
      _cancellation.check();
      transferred = true;
      return encoded;
    } catch (_) {
      _cancellation.check();
      rethrow;
    } finally {
      try {
        if (!transferred) await encoded?.close();
      } finally {
        try {
          await audio?.close();
        } finally {
          artwork.dispose();
        }
      }
    }
  }
}

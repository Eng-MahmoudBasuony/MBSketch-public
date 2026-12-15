import 'dart:io';

import '../../core/document/domain/project.dart';
import '../../features/library/data/built_in_artwork.dart';
import '../../features/video_annotation/data/native_tracking_review_factory.dart';
import '../../features/video_annotation/data/native_video_audio_mixer.dart';
import '../../features/video_annotation/data/native_video_document_access.dart';
import '../../features/video_annotation/data/native_video_export_publisher.dart';
import '../../features/video_annotation/data/native_video_frame_decoder.dart';
import '../../features/video_annotation/data/native_video_inspector.dart';
import '../../features/video_annotation/data/native_video_media_access.dart';
import '../../features/video_annotation/data/native_video_mp4_encoder.dart';
import '../../features/video_annotation/data/native_video_playback.dart';
import '../../features/video_annotation/data/native_video_tools.dart';
import '../../features/video_annotation/domain/contracts/video_document_access.dart';
import '../../features/video_annotation/domain/export/use_cases/video_export_operation.dart';
import '../../features/video_annotation/domain/sessions/video_document_cubit.dart';
import '../../features/video_annotation/domain/tracking/video_tracking_review.dart';
import '../../features/video_annotation/domain/video_target_draft.dart';
import '../../features/video_annotation/presentation/export/video_export_cubit.dart';
import '../../features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import '../../features/video_annotation/presentation/workspace/video_workspace_session.dart';

typedef VideoWorkspaceDependencies = ({
  VideoWorkspaceImportCubit importer,
  VideoExportCubit exporter,
  VideoDocumentAccess documentAccess,
  VideoTrackingReview Function(VideoDocumentCubit, VideoTargetDraft)
  createReview,
  VideoTrackingReview Function(VideoDocumentCubit, String) createExistingReview,
  Future<Graphic> Function(Map<String, dynamic>) readBuiltIn,
});

/// Probe the bundled tools before opening a route. No file grants or player
/// resources are created if the launching widget unmounts during discovery.
final class NativeVideoWorkspaceFactory {
  NativeVideoWorkspaceFactory._(this._tools);
  final NativeVideoTools _tools;
  static bool get supported => NativeVideoTools.supported;

  static Future<NativeVideoWorkspaceFactory?> discover() async {
    final tools = NativeVideoTools(Platform.resolvedExecutable);
    return await tools.available()
        ? NativeVideoWorkspaceFactory._(tools)
        : null;
  }

  /// The route takes ownership of the importer, exporter and document grants.
  /// Only the publisher outlives them until the route finishes its teardown.
  Future<void> open(
    Future<void> Function(VideoWorkspaceDependencies) show,
  ) async {
    final inspector = NativeVideoInspector(executablePath: _tools.inspector);
    final tracking = NativeTrackingReviewFactory(
      executable: _tools.tracking,
      inspector: inspector,
    );
    final importer = VideoWorkspaceImportCubit(
      access: NativeVideoMediaAccess(),
      inspector: inspector,
      createWorkspace: (document) => VideoWorkspaceSession(
        document: document,
        player: NativeVideoPlayback(),
        mixer: const NativeVideoAudioMixer(),
      ),
    );
    final publisher = NativeVideoExportPublisher();
    final exporter = VideoExportCubit(
      publisher: publisher,
      createExport: (document, progress) => VideoExportOperation(
        document: document,
        inspector: inspector,
        decoder: NativeVideoFrameDecoder(executablePath: _tools.decoder),
        mixer: const NativeVideoAudioMixer(),
        encoder: const NativeVideoMp4Encoder(),
        onProgress: progress,
      ),
    );
    try {
      await show((
        importer: importer,
        exporter: exporter,
        documentAccess: NativeVideoDocumentAccess(),
        createReview: tracking.newTarget,
        createExistingReview: tracking.existingTarget,
        readBuiltIn: readOriginalBuiltInArtwork,
      ));
    } finally {
      await publisher.close();
    }
  }
}

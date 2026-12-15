import 'package:flutter/material.dart';

import '../../../../app/lifecycle/app_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../domain/sessions/video_document_cubit.dart';
import '../export/video_export_cubit.dart';
import '../../domain/video_target_draft.dart';
import '../../domain/tracking/video_tracking_review.dart';
import 'video_workspace_import_cubit.dart';
import 'video_workspace_session.dart';
import '../../domain/contracts/video_document_access.dart';
import 'video_workspace_files.dart';
import 'video_workspace_page.dart';

/// Route ownership transfers to this composition function. The page borrows the
/// importer/session and backend factory; cleanup starts when navigation completes.
Future<void> showVideoWorkspacePage(
  BuildContext context, {
  required VideoWorkspaceImportCubit importer,
  required VideoTrackingReview Function(VideoDocumentCubit, VideoTargetDraft)
  createReview,
  VideoTrackingReview Function(VideoDocumentCubit, String)?
  createExistingReview,
  VideoDocumentAccess? documentAccess,
  AudioFileReader? audioReader,
  Future<SceneAudioFile?> Function()? pickAudio,
  Future<String?> Function()? importCustomHand,
  VideoExportCubit? exporter,
  Future<void> Function(BuildContext, VideoWorkspaceSession)? openLibrary,
  RegisterWorkspaceExitReview? registerAppExit,
  RegisterNativeCommandScope? registerNativeCommands,
}) async {
  final files = documentAccess == null
      ? null
      : VideoWorkspaceFiles(importer: importer, access: documentAccess);
  try {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VideoWorkspacePage(
          importer: importer,
          createReview: createReview,
          createExistingReview: createExistingReview,
          files: files,
          audioReader: audioReader,
          pickAudio: pickAudio,
          importCustomHand: importCustomHand,
          exporter: exporter,
          openLibrary: openLibrary,
          registerAppExit: registerAppExit,
          registerNativeCommands: registerNativeCommands,
        ),
      ),
    );
  } finally {
    try {
      await exporter?.close();
    } finally {
      // Independent file leases retain captured save data; importer closure also
      // cancels a pending source picker/inspection awaited by an open-file job.
      await Future.wait([if (files != null) files.close(), importer.close()]);
    }
  }
}

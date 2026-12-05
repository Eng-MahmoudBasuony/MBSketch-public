import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/lifecycle/application_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/application/audio_file_reader.dart';
import '../../../library/application/library_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../application/video_export_cubit.dart';
import '../../application/use_cases/video_export_operation.dart';
import '../../application/video_workspace_import_cubit.dart';
import '../../application/video_workspace_session.dart';
import '../../data/native_video_tools.dart';
import '../../data/native_tracking_review_factory.dart';
import '../../data/native_video_inspector.dart';
import '../../data/native_video_media_access.dart';
import '../../data/native_video_document_access.dart';
import '../../data/native_video_playback.dart';
import '../../data/native_video_audio_mixer.dart';
import '../../data/native_video_frame_decoder.dart';
import '../../data/native_video_mp4_encoder.dart';
import '../../data/native_video_export_publisher.dart';
import 'video_workspace_page.dart';
import '../library/video_library_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

bool get nativeVideoWorkspaceSupported => NativeVideoTools.supported;

/// Desktop composition transfers native/file owners to the independent route;
/// library, picker, waveform cache and app menu/exit scopes remain borrowed.
Future<void> openNativeVideoWorkspace(
  BuildContext context, {
  required LibraryCubit library,
  required List<Map<String, dynamic>> catalog,
  required AudioFileReader audioReader,
  required Future<SceneAudioFile?> Function() pickAudio,
  Future<String?> Function()? importCustomHand,
  required RegisterWorkspaceExitReview registerAppExit,
  required RegisterNativeCommandScope registerNativeCommands,
}) async {
  final tools = NativeVideoTools(Platform.resolvedExecutable);
  if (!await tools.available()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText(
            context.l10n.videoToolsMissingBuildUseCompleteMacOsApplication,
          ),
        ),
      );
    }
    return;
  }
  if (!context.mounted) return;
  final inspector = NativeVideoInspector(executablePath: tools.inspector);
  final tracking = NativeTrackingReviewFactory(
    executable: tools.tracking,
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
      decoder: NativeVideoFrameDecoder(executablePath: tools.decoder),
      mixer: const NativeVideoAudioMixer(),
      encoder: const NativeVideoMp4Encoder(),
      onProgress: progress,
    ),
  );
  try {
    await showVideoWorkspacePage(
      context,
      importer: importer,
      documentAccess: NativeVideoDocumentAccess(),
      createReview: tracking.newTarget,
      createExistingReview: tracking.existingTarget,
      audioReader: audioReader,
      pickAudio: pickAudio,
      importCustomHand: importCustomHand,
      exporter: exporter,
      registerAppExit: registerAppExit,
      registerNativeCommands: registerNativeCommands,
      openLibrary: (context, session) => showVideoLibraryDialog(
        context,
        session: session,
        library: library,
        catalog: catalog,
        drawDuration: const Duration(seconds: 1),
        readBuiltIn: (item) async => Graphic(
          name: item['name'] as String,
          svg: await rootBundle.loadString(item['asset'] as String),
        ),
      ),
    );
  } finally {
    await publisher.close();
  }
}

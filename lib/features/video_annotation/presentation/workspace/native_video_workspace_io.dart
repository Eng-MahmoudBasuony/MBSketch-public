import 'package:flutter/material.dart';

import '../../../../app/di/native_video_workspace_dependencies_io.dart';
import '../../../../app/lifecycle/app_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../library/domain/sessions/library_cubit.dart';
import '../library/video_library_dialog.dart';
import 'video_workspace_route.dart';

bool get nativeVideoWorkspaceSupported => NativeVideoWorkspaceFactory.supported;

/// Desktop composition transfers native/file owners to the independent route;
/// library, picker, waveform cache and app menu/exit scopes remain borrowed.
Future<void> openNativeVideoWorkspace(
  BuildContext context, {
  required LibraryCubit library,
  required List<Map<String, dynamic>> catalog,
  required AudioFileReader audioReader,
  required Future<SceneAudioFile?> Function() pickAudio,
  Future<String?> Function()? importCustomHand,
  Future<Graphic> Function(Map<String, dynamic>)? readBuiltIn,
  required RegisterWorkspaceExitReview registerAppExit,
  required RegisterNativeCommandScope registerNativeCommands,
}) async {
  final factory = await NativeVideoWorkspaceFactory.discover();
  if (factory == null) {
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
  await factory.open(
    (services) => showVideoWorkspacePage(
      context,
      importer: services.importer,
      documentAccess: services.documentAccess,
      createReview: services.createReview,
      createExistingReview: services.createExistingReview,
      audioReader: audioReader,
      pickAudio: pickAudio,
      importCustomHand: importCustomHand,
      exporter: services.exporter,
      registerAppExit: registerAppExit,
      registerNativeCommands: registerNativeCommands,
      openLibrary: (context, session) => showVideoLibraryDialog(
        context,
        session: session,
        library: library,
        catalog: catalog,
        drawDuration: const Duration(seconds: 1),
        readBuiltIn: readBuiltIn ?? services.readBuiltIn,
      ),
    ),
  );
}

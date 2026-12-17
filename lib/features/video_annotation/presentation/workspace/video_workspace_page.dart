import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../../app/lifecycle/app_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../domain/sessions/video_document_cubit.dart';
import '../export/video_export_cubit.dart';
import '../../domain/video_target_draft.dart';
import '../../domain/tracking/video_tracking_review.dart';
import 'video_workspace_import_cubit.dart';
import 'video_workspace_session.dart';
import 'video_workspace_files.dart';
import '../../domain/contracts/video_portable_copy_access.dart';
import '../portable_copy/video_portable_copy_cubit.dart';
import 'video_native_commands.dart';
import 'widgets/video_file_actions.dart';
import '../drawing_settings/video_drawing_settings_dialog.dart';
import 'video_workspace_exit_guard.dart';
import '../target_selection/video_target_selection_dialog.dart';
import '../tracking_review/video_tracking_review_dialog.dart';
import 'video_workspace_view.dart';
import '../audio_editor/video_audio_dialog.dart';
import '../export/video_export_dialog.dart';
import '../portable_copy/video_portable_copy_dialog.dart';
import 'widgets/video_import_panel.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/video_session_action.dart';

part 'video_workspace_output.dart';
part 'video_workspace_edits.dart';
part 'video_workspace_operations.dart';
part 'widgets/video_workspace_scaffold.dart';

class VideoWorkspacePage extends StatefulWidget {
  const VideoWorkspacePage({
    super.key,
    required this.importer,
    required this.createReview,
    this.createExistingReview,
    this.files,
    this.audioReader,
    this.pickAudio,
    this.importCustomHand,
    this.exporter,
    this.openLibrary,
    this.registerAppExit,
    this.registerNativeCommands,
  }) : assert((audioReader == null) == (pickAudio == null));
  final VideoWorkspaceImportCubit importer;
  final VideoTrackingReview Function(VideoDocumentCubit, VideoTargetDraft)
  createReview;
  final VideoTrackingReview Function(VideoDocumentCubit, String)?
  createExistingReview;
  final VideoWorkspaceFiles? files;
  final AudioFileReader? audioReader;
  final Future<SceneAudioFile?> Function()? pickAudio;
  final Future<String?> Function()? importCustomHand;
  final VideoExportCubit? exporter;
  final Future<void> Function(BuildContext, VideoWorkspaceSession)? openLibrary;
  final RegisterWorkspaceExitReview? registerAppExit;
  final RegisterNativeCommandScope? registerNativeCommands;
  @override
  State<VideoWorkspacePage> createState() => _VideoWorkspacePageState();
}

class _VideoWorkspacePageState extends State<VideoWorkspacePage>
    with _WorkspaceOperations {
  @override
  Widget build(BuildContext context) {
    final page = _VideoWorkspaceScaffold(
      importer: widget.importer,
      files: widget.files,
      onDrawing: _operationActive ? null : drawingSettings,
      onCopy: copying || exporting ? null : portableCopy,
      showExport: widget.exporter != null,
      onExport: widget.exporter == null || exporting ? null : export,
      onTrack: tracking ? null : track,
      onReview: tracking || widget.createExistingReview == null
          ? null
          : (session, id) => track(session, targetId: id),
      onAudio: widget.audioReader == null || editingAudio ? null : audio,
      onLibrary: widget.openLibrary == null || insertingLibrary
          ? null
          : library,
    );
    final files = widget.files;
    return files == null
        ? page
        : VideoWorkspaceExitGuard(
            files: files,
            registerAppExit: widget.registerAppExit,
            operationBusy: _blocksExit,
            child: page,
          );
  }
}

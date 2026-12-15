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

class _VideoWorkspacePageState extends State<VideoWorkspacePage> {
  VideoNativeCommands? _nativeCommands;
  @override
  void initState() {
    super.initState();
    _attachNativeCommands();
  }

  void _attachNativeCommands() {
    final previous = _nativeCommands;
    if (previous != null) unawaited(previous.close());
    _nativeCommands = null;
    final register = widget.registerNativeCommands;
    if (register != null) {
      _nativeCommands = VideoNativeCommands(
        registration: register(),
        importer: widget.importer,
        files: widget.files,
        busy: () => _operationActive,
        onSettings: () {
          final session = widget.importer.state.workspace;
          if (mounted && session != null) drawingSettings(session);
        },
        onClose: () {
          if (mounted) Navigator.of(context).maybePop();
        },
        onExport: widget.exporter == null
            ? null
            : () {
                final session = widget.importer.state.workspace;
                if (mounted && session != null) export(session);
              },
      );
    }
  }

  @override
  void didUpdateWidget(covariant VideoWorkspacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.importer != widget.importer ||
        oldWidget.files != widget.files ||
        oldWidget.exporter != widget.exporter ||
        oldWidget.registerNativeCommands != widget.registerNativeCommands) {
      _attachNativeCommands();
    }
  }

  @override
  void dispose() {
    final commands = _nativeCommands;
    if (commands != null) unawaited(commands.close());
    super.dispose();
  }

  final _active = <_WorkspaceOperation>{};
  bool get _operationActive => _active.isNotEmpty;
  bool get tracking => _active.contains(_WorkspaceOperation.tracking);
  bool get editingAudio => _active.contains(_WorkspaceOperation.editingAudio);
  bool get exporting => _active.contains(_WorkspaceOperation.exporting);
  bool get insertingLibrary =>
      _active.contains(_WorkspaceOperation.insertingLibrary);
  bool get copying => _active.contains(_WorkspaceOperation.copying);
  bool get editingDrawing =>
      _active.contains(_WorkspaceOperation.editingDrawing);

  Future<void> _run(
    _WorkspaceOperation operation,
    Future<void> Function() action,
  ) async {
    if (!mounted || _active.contains(operation)) return;
    setState(() => _active.add(operation));
    _nativeCommands?.refresh();
    try {
      await action();
    } finally {
      if (mounted) setState(() => _active.remove(operation));
      _nativeCommands?.refresh();
    }
  }

  Future<void> drawingSettings(VideoWorkspaceSession session) async {
    if (_operationActive) return;
    await _run(_WorkspaceOperation.editingDrawing, () async {
      final clock = await session.preparePausedEdit();
      if (!mounted ||
          clock == null ||
          !identical(widget.importer.state.workspace, session)) {
        return;
      }
      await showVideoDrawingSettingsDialog(
        context,
        session.document,
        importCustomHand: widget.importCustomHand,
      );
    });
  }

  VideoPortableCopyCubit? _portableCopyOwner;

  Future<void> portableCopy() async {
    final files = widget.files;
    final save = files?.state.save;
    final access = files?.access;
    if (copying ||
        exporting ||
        save == null ||
        access is! VideoPortableCopyAccess) {
      return;
    }
    await _run(_WorkspaceOperation.copying, () async {
      final owner = VideoPortableCopyCubit(
        access: access as VideoPortableCopyAccess,
        snapshot: save.capture(),
      );
      _portableCopyOwner = owner;
      try {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => VideoPortableCopyDialog(owner: owner),
        );
      } finally {
        try {
          await owner.close();
        } finally {
          _portableCopyOwner = null;
        }
      }
    });
  }

  // One second is the editable initial span for a newly drawn annotation. The
  // source duration is still authoritative; short-source conflicts stay explicit.
  static const initialDrawDuration = Duration(seconds: 1);

  Future<void> library(VideoWorkspaceSession session) async {
    if (insertingLibrary || tracking || editingAudio || exporting) return;
    await _run(_WorkspaceOperation.insertingLibrary, () async {
      final clock = await session.preparePausedEdit();
      if (!mounted ||
          clock == null ||
          !identical(widget.importer.state.workspace, session)) {
        return;
      }
      await widget.openLibrary!(context, session);
    });
  }

  Future<void> export(VideoWorkspaceSession session) async {
    if (exporting || widget.exporter == null || widget.exporter!.state.busy) {
      return;
    }
    await _run(_WorkspaceOperation.exporting, () async {
      final position = await session.preparePausedEdit();
      if (!mounted || !identical(widget.importer.state.workspace, session)) {
        return;
      }
      if (position == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              context.l10n.pauseVideoSuccessfullyBeforeExporting,
            ),
          ),
        );
        return;
      }
      await showVideoExportDialog(
        context,
        owner: widget.exporter!,
        snapshot: session.document.state.document,
      );
    });
  }

  Future<void> audio(VideoWorkspaceSession session) async {
    if (editingAudio) return;
    await _run(_WorkspaceOperation.editingAudio, () async {
      final insertionTime = await session.prepareAudioEdit();
      if (!mounted) return;
      if (!identical(widget.importer.state.workspace, session)) return;
      if (insertionTime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              context.l10n.pauseVideoSuccessfullyBeforeEditingAudio,
            ),
          ),
        );
        return;
      }
      await showVideoAudioDialog(
        context,
        owner: session.document,
        reader: widget.audioReader!,
        pickAudio: widget.pickAudio!,
        insertionTime: insertionTime,
      );
    });
  }

  Future<void> track(VideoWorkspaceSession session, {String? targetId}) async {
    if (tracking) return;
    await _run(_WorkspaceOperation.tracking, () async {
      try {
        final VideoTrackingReview review;
        if (targetId != null) {
          final factory = widget.createExistingReview;
          if (factory == null) return;
          review = factory(session.document, targetId);
        } else {
          final draft = await showVideoTargetSelectionDialog(
            context,
            session: session,
          );
          if (draft == null || !mounted) return;
          review = widget.createReview(session.document, draft);
        }
        await showVideoTrackingReviewDialog(
          context,
          session: session,
          review: review,
        );
      } on StateError {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText(
                context.l10n.targetVideoChangedReopenTrackingReview,
              ),
            ),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _page(context);
    final files = widget.files;
    return files == null
        ? page
        : VideoWorkspaceExitGuard(
            files: files,
            registerAppExit: widget.registerAppExit,
            operationBusy: () =>
                tracking ||
                editingAudio ||
                insertingLibrary ||
                editingDrawing ||
                (_portableCopyOwner?.state.busy ?? false) ||
                (widget.exporter?.state.busy ?? false),
            child: page,
          );
  }

  Widget _page(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppText(context.l10n.videoAnnotation),
      actions: [
        _VideoSessionAction(
          importer: widget.importer,
          tooltip: context.l10n.drawingHand,
          icon: Icons.draw_outlined,
          onPressed: _operationActive ? null : drawingSettings,
        ),
        if (widget.files != null) VideoFileActions(files: widget.files!),
        if (widget.files?.access is VideoPortableCopyAccess)
          BlocBuilder<VideoWorkspaceFiles, VideoWorkspaceFilesState>(
            bloc: widget.files!,
            builder: (context, state) => AppIconButton(
              tooltip: context.l10n.savePortableCopy,
              onPressed:
                  state.save == null || state.choosing || copying || exporting
                  ? null
                  : portableCopy,
              icon: const Icon(Icons.folder_copy_outlined),
            ),
          ),
        if (widget.exporter != null)
          _VideoSessionAction(
            importer: widget.importer,
            tooltip: context.l10n.exportMp4,
            icon: Icons.file_download_outlined,
            onPressed: exporting ? null : export,
          ),
      ],
    ),
    body: BlocBuilder<VideoWorkspaceImportCubit, VideoWorkspaceImportState>(
      bloc: widget.importer,
      builder: (context, state) {
        final workspace = state.workspace;
        if (state.phase == VideoWorkspaceImportPhase.ready &&
            workspace != null) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: VideoWorkspaceView(
              session: workspace,
              drawDuration: initialDrawDuration,
              annotationName: context.l10n.videoAnnotation,
              onTrackTarget: tracking ? null : () => track(workspace),
              onReviewTarget: tracking || widget.createExistingReview == null
                  ? null
                  : (id) => track(workspace, targetId: id),
              onAudio: widget.audioReader == null || editingAudio
                  ? null
                  : () => audio(workspace),
              onLibrary: widget.openLibrary == null || insertingLibrary
                  ? null
                  : () => library(workspace),
            ),
          );
        }
        return VideoImportPanel(
          state: state,
          files: widget.files,
          onImport: widget.files?.importVideo ?? widget.importer.choose,
        );
      },
    ),
  );
}

enum _WorkspaceOperation {
  tracking,
  editingAudio,
  exporting,
  insertingLibrary,
  copying,
  editingDrawing,
}

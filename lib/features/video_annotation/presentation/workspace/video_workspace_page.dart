import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../../app/lifecycle/application_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/application/audio_file_reader.dart';
import '../../application/video_document_cubit.dart';
import '../../application/video_export_cubit.dart';
import '../../application/video_target_draft.dart';
import '../../application/video_tracking_review.dart';
import '../../application/video_workspace_import_cubit.dart';
import '../../application/video_workspace_session.dart';
import '../../application/video_document_access.dart';
import '../../application/video_workspace_files.dart';
import '../../application/video_portable_copy_access.dart';
import '../../application/video_portable_copy_cubit.dart';
import '../../application/video_native_commands.dart';
import 'widgets/video_file_actions.dart';
import '../drawing_settings/video_drawing_settings_dialog.dart';
import 'video_workspace_exit_guard.dart';
import '../target_selection/video_target_selection_dialog.dart';
import '../tracking_review/video_tracking_review_dialog.dart';
import 'video_workspace_view.dart';
import '../audio_editor/video_audio_dialog.dart';
import '../export/video_export_dialog.dart';
import '../portable_copy/video_portable_copy_dialog.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Route ownership transfers to this composition function. The page borrows the
/// importer/session and backend factory; unmount happens before native teardown.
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
        busy: () =>
            tracking ||
            editingAudio ||
            exporting ||
            copying ||
            insertingLibrary ||
            editingDrawing,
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

  bool tracking = false;
  bool editingAudio = false;
  bool exporting = false;
  bool insertingLibrary = false;
  bool copying = false;
  bool editingDrawing = false;

  Future<void> drawingSettings(VideoWorkspaceSession session) async {
    if (editingDrawing ||
        tracking ||
        editingAudio ||
        exporting ||
        copying ||
        insertingLibrary) {
      return;
    }
    setState(() => editingDrawing = true);
    _nativeCommands?.refresh();
    try {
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
    } finally {
      if (mounted) setState(() => editingDrawing = false);
      _nativeCommands?.refresh();
    }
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
    setState(() => copying = true);
    _nativeCommands?.refresh();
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
      await owner.close();
      _portableCopyOwner = null;
      if (mounted) setState(() => copying = false);
      _nativeCommands?.refresh();
    }
  }

  // One second is the editable initial span for a newly drawn annotation. The
  // source duration is still authoritative; short-source conflicts stay explicit.
  static const initialDrawDuration = Duration(seconds: 1);

  Future<void> library(VideoWorkspaceSession session) async {
    if (insertingLibrary || tracking || editingAudio || exporting) return;
    setState(() => insertingLibrary = true);
    _nativeCommands?.refresh();
    try {
      final clock = await session.preparePausedEdit();
      if (!mounted ||
          clock == null ||
          !identical(widget.importer.state.workspace, session)) {
        return;
      }
      await widget.openLibrary!(context, session);
    } finally {
      if (mounted) setState(() => insertingLibrary = false);
      _nativeCommands?.refresh();
    }
  }

  Future<void> export(VideoWorkspaceSession session) async {
    if (exporting || widget.exporter == null || widget.exporter!.state.busy) {
      return;
    }
    setState(() => exporting = true);
    _nativeCommands?.refresh();
    try {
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
    } finally {
      if (mounted) setState(() => exporting = false);
      _nativeCommands?.refresh();
    }
  }

  Future<void> audio(VideoWorkspaceSession session) async {
    if (editingAudio) return;
    setState(() => editingAudio = true);
    _nativeCommands?.refresh();
    try {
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
    } finally {
      if (mounted) setState(() => editingAudio = false);
      _nativeCommands?.refresh();
    }
  }

  Future<void> track(VideoWorkspaceSession session, {String? targetId}) async {
    if (tracking) return;
    setState(() => tracking = true);
    _nativeCommands?.refresh();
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
    } finally {
      if (mounted) setState(() => tracking = false);
      _nativeCommands?.refresh();
    }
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
        BlocSelector<
          VideoWorkspaceImportCubit,
          VideoWorkspaceImportState,
          VideoWorkspaceSession?
        >(
          bloc: widget.importer,
          selector: (state) => state.phase == VideoWorkspaceImportPhase.ready
              ? state.workspace
              : null,
          builder: (context, session) => AppIconButton(
            tooltip: context.l10n.drawingHand,
            onPressed:
                session == null ||
                    editingDrawing ||
                    tracking ||
                    editingAudio ||
                    exporting ||
                    copying ||
                    insertingLibrary
                ? null
                : () => drawingSettings(session),
            icon: const Icon(Icons.draw_outlined),
          ),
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
          BlocSelector<
            VideoWorkspaceImportCubit,
            VideoWorkspaceImportState,
            VideoWorkspaceSession?
          >(
            bloc: widget.importer,
            selector: (state) => state.phase == VideoWorkspaceImportPhase.ready
                ? state.workspace
                : null,
            builder: (context, session) => AppIconButton(
              tooltip: context.l10n.exportMp4,
              onPressed: session == null || exporting
                  ? null
                  : () => export(session),
              icon: const Icon(Icons.file_download_outlined),
            ),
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
        final idle =
            state.phase == VideoWorkspaceImportPhase.idle ||
            state.phase == VideoWorkspaceImportPhase.failed;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(
                  context.l10n.importVideoPauseOnTargetThenDrawReviewTracking,
                ),
                const SizedBox(height: 16),
                if (!idle) ...[
                  const AppProgressIndicator(),
                  const SizedBox(height: 12),
                  AppText(switch (state.phase) {
                    VideoWorkspaceImportPhase.choosing =>
                      context.l10n.chooseVideoFile,
                    VideoWorkspaceImportPhase.inspecting =>
                      context.l10n.checkingVideoFramesSourceIdentity,
                    _ => context.l10n.preparingPreview,
                  }),
                ],
                if (state.phase == VideoWorkspaceImportPhase.failed)
                  AppText(
                    (state.cleanupError == null
                        ? context.l10n.videoCouldNotPrepared
                        : context.l10n.closeWorkspaceRetryImportingVideo),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (idle)
                  AppButton.primaryIcon(
                    onPressed: state.cleanupError == null
                        ? widget.files?.importVideo ?? widget.importer.choose
                        : null,
                    icon: const Icon(Icons.video_file_outlined),
                    label: AppText(context.l10n.importVideo),
                  ),
                if (idle && widget.files != null) ...[
                  const SizedBox(height: 12),
                  BlocBuilder<VideoWorkspaceFiles, VideoWorkspaceFilesState>(
                    bloc: widget.files!,
                    builder: (context, files) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (files.choosing) const AppProgressIndicator(),
                        if (files.error != null)
                          AppText(
                            (files.needsSource
                                ? context
                                      .l10n
                                      .locateOriginalVideoContentWillVerifiedBeforeReopening
                                : context.l10n.videoDocumentCouldNotOpened),
                          ),
                        if (files.needsSource)
                          AppButton.primaryIcon(
                            onPressed: files.choosing
                                ? null
                                : widget.files!.relinkMissingSource,
                            icon: const Icon(Icons.link),
                            label: AppText(context.l10n.locateOriginalVideo),
                          ),
                        AppButton.secondaryIcon(
                          onPressed: files.choosing ? null : widget.files!.open,
                          icon: const Icon(Icons.folder_open),
                          label: AppText(
                            context.l10n.openVideoDocumentPortableFolder,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

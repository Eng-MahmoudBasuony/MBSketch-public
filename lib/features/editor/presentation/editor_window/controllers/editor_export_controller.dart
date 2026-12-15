import 'package:flutter/material.dart';

import '../../../../../core/document/domain/export_destination.dart';
import '../../../../../core/document/domain/mp4_encoding.dart';
import '../../../../../core/media/export_service.dart';
import '../../../../../core/platform/file_picker_memory.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/export_timeline.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/dialog_completion.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../export_session/presentation/export_progress/export_session_cubit.dart';
import '../../../../export_session/presentation/export/export_error_text.dart';
import '../../../../export_session/presentation/export_progress/export_session_progress_dialog.dart';
import '../../../../output_variants/domain/output_composition.dart';
import '../../../../platform_export/domain/export_delivery.dart';
import '../../../domain/document/editor_cubit.dart';
import '../widgets/editor_export_chooser.dart';

/// Owns a single pending chooser and sequential export sessions. Rendering,
/// file preferences and the document remain owned by the editor window.
class EditorExportController {
  EditorExportController({
    required this.editor,
    required this.art,
    required this.renderer,
    required this.pickerMemory,
    required this.stop,
    required this.onExporting,
    required this.message,
  });
  final EditorCubit editor;
  final ArtworkStore art;
  final DoodleRenderer renderer;
  final FilePickerMemory pickerMemory;
  final VoidCallback stop;
  final ValueChanged<bool> onExporting;
  final void Function(String, FeedbackKind) message;

  Future<void>? _exportFlow;
  ExportSessionCubit? _activeExportSession;
  Future<void>? closeActive() => _activeExportSession?.close();

  Future<void> export(BuildContext context) {
    final pending = _exportFlow;
    if (pending != null) return pending;
    // Install the lifetime before any picker, preparation or encoder callback
    // can run. Every caller shares the complete chooser/preparation/batch flow.
    final epoch = editor.documentEpoch;
    return _exportFlow =
        Future<void>(() {
              if (!context.mounted) return Future<void>.value();
              return _runExportFlow(context, epoch);
            })
            .catchError((Object error, StackTrace stack) {
              if (context.mounted &&
                  !editor.isClosed &&
                  editor.documentEpoch == epoch) {
                Error.throwWithStackTrace(error, stack);
              }
            })
            .whenComplete(() {
              _exportFlow = null;
            });
  }

  Future<void> _runExportFlow(BuildContext context, int epoch) async {
    bool current() => !editor.isClosed && editor.documentEpoch == epoch;
    if (!context.mounted || !current()) return;
    final source = editor.state.project;
    var plan = editor.state.plan;
    if (plan != null && !identical(plan.project, source)) {
      plan = await ProjectPlan.build(source, art);
      if (!context.mounted || !current()) return;
    }
    if (plan == null || plan.duration <= 0) {
      message(context.l10n.addGraphicBeforeExporting, FeedbackKind.info);
      return;
    }
    final sourceDuration =
        exportFrameCount(plan) / source.settings.videoRate.fps;
    final lastFormat = await pickerMemory.lastExportFormat();
    if (!context.mounted || !current()) return;

    final choice = await chooseEditorExport(
      context,
      editor: editor,
      art: art,
      source: source,
      sourceDuration: sourceDuration,
      lastFormat: lastFormat,
      stop: stop,
    );
    if (choice == null || !context.mounted || !current()) return;
    final format = choice.format;
    final snapshot = editor.state.project;
    if (format == 'platform') {
      try {
        final deliveries = resolveDeliveries(
          snapshot,
          ExportDestination.all.where(
            (d) => choice.destinations.contains(d.id),
          ),
          sourceDuration,
          preferred: choice.preferred,
        );
        for (final delivery in deliveries) {
          final selectedPlan = await ProjectPlan.build(
            delivery.project(snapshot),
            art,
          );
          if (!current() ||
              !context.mounted ||
              !await _exportPreparedPlan(
                context,
                selectedPlan,
                'mp4',
                encoding: delivery.destination.encoding(snapshot.settings),
              )) {
            return;
          }
        }
      } on OutputValidationFailure catch (e) {
        if (context.mounted) {
          message(context.localizeMessage(e.message), FeedbackKind.error);
        }
      }
      return;
    }
    final targets = choice.targets;
    for (final id in targets) {
      ProjectPlan selectedPlan;
      try {
        final variant = id.isEmpty
            ? null
            : snapshot.outputVariants.where((v) => v.id == id).firstOrNull;
        if (id.isNotEmpty && variant == null) return;
        final project = variant == null
            ? snapshot
            : composeOutput(
                snapshot,
                variant,
              ).copyWith(title: '${snapshot.title} - ${variant.name}');
        selectedPlan = await ProjectPlan.build(project, art);
      } on OutputValidationFailure catch (e) {
        if (!context.mounted || !current()) return;
        message(context.localizeMessage(e.message), FeedbackKind.error);
        return;
      }
      if (!context.mounted || !current()) return;
      if (!await _exportPreparedPlan(context, selectedPlan, format)) return;
    }
  }

  Future<bool> _exportPreparedPlan(
    BuildContext context,
    ProjectPlan plan,
    String format, {
    Mp4Encoding? encoding,
  }) async {
    if (!context.mounted || _activeExportSession != null) return false;
    stop();
    final session = ExportSessionCubit(
      encode: (cancellation, progress) => ExportService(
        cancellation: cancellation,
      ).artifact(plan, renderer, progress, format: format, encoding: encoding),
      deliver: (artifact, cancellation) => pickerMemory.saveArtifact(
        fileName: '${plan.project.title}.$format',
        artifact: artifact,
        mimeType: format == 'mp4'
            ? 'video/mp4'
            : format == 'mov'
            ? 'video/quicktime'
            : 'application/zip',
        format: format,
        cancellation: cancellation,
      ),
    );
    _activeExportSession = session;
    onExporting(true);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ExportSessionProgressDialog(session: session),
    );
    final shown = navigator.push(route);
    try {
      await session.run();
    } finally {
      await session.close();
      if (route.isActive) route.navigator?.removeRoute(route);
      await waitForDialogCompletion(route, shown);
      if (identical(_activeExportSession, session)) _activeExportSession = null;
      if (context.mounted) onExporting(false);
    }
    final state = session.state;
    if (!context.mounted) return state.succeeded;
    if (state.succeeded) {
      message(
        state.delivery?.kind == ExportDeliveryKind.downloadStarted
            ? context.l10n.exportDownloadStarted
            : context.l10n.exportSaved,
        FeedbackKind.success,
      );
    } else if (state.phase == ExportSessionPhase.cancelled) {
      if (state.cancelRequested || state.error is ExportCancelled) {
        message(context.l10n.exportCancelledStatus, FeedbackKind.info);
      }
    } else if (state.error != null) {
      message(exportErrorText(state.error!), FeedbackKind.error);
    }
    if (state.cleanupError != null) {
      message(
        context.l10n.temporaryExportFilesCouldNotRemoved,
        FeedbackKind.warning,
      );
    }
    if (state.delivery?.preferenceError != null) {
      message(
        context.l10n.exportPreferencesCouldNotSaved,
        FeedbackKind.warning,
      );
    }
    return state.succeeded;
  }
}

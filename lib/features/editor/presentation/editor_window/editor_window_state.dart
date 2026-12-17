import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../app/di/library_dependencies.dart';
import '../../../../app/lifecycle/app_exit_review.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/snapping.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../home/presentation/home/home_page.dart';
import '../../../segment_preview/domain/preview_range.dart';
import '../../../startup/presentation/startup/startup_cubit.dart';
import '../../../startup/presentation/startup/startup_intro_cubit.dart';
import '../../../startup/presentation/startup/startup_view.dart';
import '../../domain/document/editor_cubit.dart';
import '../../domain/playback_reconciliation.dart';
import 'bindings/editor_bindings.dart';
import 'controllers/editor_export_controller.dart';
import 'editor_session.dart';

part 'bindings/window_commands.dart';
part 'editor_startup.dart';

/// Owns the subscriptions and resource lifetime of one mounted editor.
class EditorWindowState extends EditorSession
    with _WindowCommands, _EditorStartup {
  @override
  final selectionDrag = SelectionDrag();
  @override
  void initState() {
    super.initState();
    intro = StartupIntroCubit(
      startup: startup,
      audio: startupAudio,
      soundEnabled: widget.initialStartupSoundEnabled,
      saveSoundEnabled: startupSoundPreferences.save,
    );
    appExit = AppExitReview(primary: _bindings.projects.mayClose);
    exitListener = AppLifecycleListener(
      onExitRequested: () async {
        if (exporting) return AppExitResponse.cancel;
        return await appExit.request()
            ? AppExitResponse.exit
            : AppExitResponse.cancel;
      },
    );
    saveSubscription = projectSave.stream.listen((_) {
      if (mounted) setState(() {});
    });
    scopeSubscription = playbackScope.stream.listen((_) {
      if (mounted) setState(() {});
    });
    var previousOrder = drawingOrder.state;
    drawingOrderSubscription = drawingOrder.stream.listen((order) {
      if (!mounted) return;
      if (order.stale && preview) _bindings.playback.stop();
      if (order.errorKey != null && order.errorKey != previousOrder.errorKey) {
        message(localizeMessage(order.errorKey!));
      }
      if (order.active != previousOrder.active) setState(() {});
      previousOrder = order;
    });
    initialize();
  }

  @override
  void dispose() {
    final exportClosing = _exportController?.closeActive();
    cameraPreview.dispose();
    cameraDraft?.close();
    if (_bindings.camera.cameraCompletion != null &&
        !_bindings.camera.cameraCompletion!.isCompleted) {
      _bindings.camera.cameraCompletion!.complete(null);
    }
    unawaited(intro.close());
    startup.close();
    unawaited(startupArtwork.dispose());
    selectionDrag.reset();
    layerPanel.close();
    layerReveal.dispose();
    drawingOrderSubscription?.cancel();
    drawingOrder.close();
    recoverySave.close();
    saveSubscription?.cancel();
    projectSave.close();
    recentProjects.close();
    exitListener?.dispose();
    appExit.close();
    nativeCommandScope.close();
    librarySubscription?.cancel();
    libraryCubit.close();
    snapshots.close();
    subscription?.cancel();
    scopeSubscription?.cancel();
    previewStart.close();
    playbackScope.close();
    ticker.dispose();
    previewTime.dispose();
    transform.dispose();
    audio.dispose();
    unawaited(startupAudio.dispose());
    drawing.close();
    unawaited(connection?.close());
    editor.close();
    if (exportClosing == null) {
      art.dispose();
    } else {
      unawaited(
        exportClosing.whenComplete(art.dispose).catchError((
          Object error,
          StackTrace stack,
        ) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'export session disposal',
            ),
          );
        }),
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _startupContent(context);

  @override
  Widget timeline(EditorState s) {
    return _bindings.timeline.build(s);
  }
}

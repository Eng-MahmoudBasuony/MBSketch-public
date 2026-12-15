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

/// Mounting, startup and cleanup stay together to make resource ownership
/// explicit. Feature Cubits own document changes and their history.
class EditorWindowState extends EditorSession {
  late final _bindings = EditorBindings(this);

  @override
  void tick(Duration elapsed) => _bindings.playback.tick(elapsed);

  @override
  void selectOnBoard(String? id, {bool additive = false}) =>
      _bindings.selection.selectOnBoard(id, additive: additive);

  // Keep window commands used by native integrations and existing callers.
  late final editFocus = _bindings.camera.editFocus;
  late final focusSelectedElement = _bindings.camera.focusSelectedElement;
  late final editCameraEffect = _bindings.camera.editCameraEffect;
  late final cameraDialog = _bindings.camera.cameraDialog;
  late final beginDrawingOrder = _bindings.order.beginDrawingOrder;
  late final editDrawingOrder = _bindings.order.editDrawingOrder;
  late final cancelDrawingOrder = _bindings.order.cancelDrawingOrder;
  late final applyDrawingOrder = _bindings.order.applyDrawingOrder;
  late final previewDrawingOrder = _bindings.order.previewDrawingOrder;
  late final nativeCommands = _bindings.commands.nativeCommands;
  late final importLibrarySvgs = _bindings.media.importLibrarySvgs;
  late final importImage = _bindings.media.importImage;
  late final importSvg = _bindings.media.importSvg;
  late final addAsset = _bindings.media.addAsset;
  late final textEditor = _bindings.media.textEditor;
  PreviewRange? get previewRange => _bindings.playback.previewRange;
  late final stop = _bindings.playback.stop;
  late final choosePlaybackScope = _bindings.playback.choosePlaybackScope;
  late final startPreview = _bindings.playback.startPreview;
  late final adjustPreviewRange = _bindings.playback.adjustPreviewRange;
  late final togglePlay = _bindings.playback.togglePlay;
  late final seek = _bindings.playback.seek;
  late final mayClose = _bindings.projects.mayClose;
  late final openProject = _bindings.projects.openProject;
  late final save = _bindings.projects.save;
  late final projectSettings = _bindings.scenes.projectSettings;
  late final sceneSettings = _bindings.scenes.sceneSettings;
  late final audioSettings = _bindings.scenes.audioSettings;
  late final selectAllWithoutReveal =
      _bindings.selection.selectAllWithoutReveal;
  late final zoom = _bindings.selection.zoom;
  late final showScriptStudio = _bindings.studio.showScriptStudio;
  late final addTemplate = _bindings.studio.addTemplate;

  int get libraryTab => _bindings.library.libraryTab;
  set libraryTab(int value) => _bindings.library.libraryTab = value;
  String get filter => _bindings.library.filter;
  set filter(String value) => _bindings.library.filter = value;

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

  Future<void> initialize() async {
    if (startup.state.status == StartupStatus.failed) {
      await startupArtwork.retryFailed();
    }
    if (mounted) await startup.start();
  }

  @override
  Future<void> prepareStartup(StartupStage stage) async {
    switch (stage) {
      case StartupStage.catalog:
        await startupArtwork.load();
        if (!mounted) return;
        if (!startupArtwork.isReady) {
          throw startupArtwork.error ??
              StateError('Startup artwork unavailable');
        }
        if (!widget.showDemo) await precacheHomeArtwork(context);
        if (!mounted) return;
        catalog = await widget.readCatalog();
      case StartupStage.hands:
        await art.loadHands();
      case StartupStage.library:
        await libraryCubit.load();
        if (!mounted) return;
        librarySubscription ??= libraryCubit.stream.listen((_) {
          if (mounted) setState(() {});
        });
      case StartupStage.recentProjects:
        // Recent-project metadata failures retain their existing nonfatal UI.
        await recentProjects.load();
      case StartupStage.recovery:
        recovery = await store.recovery();
      case StartupStage.editor:
        if (widget.showDemo && !launched) {
          final project = await demo();
          if (!mounted) return;
          editor.load(project);
          launched = true;
          if (editor.state.busy) {
            await editor.stream.firstWhere((state) => !state.busy);
          }
        } else {
          if (widget.showDemo && launched) {
            await art.discardFailedLoadsFor(
              editor.state.project.scenes.expand((scene) => scene.graphics),
            );
            if (!mounted) return;
          }
          await editor.rebuild();
        }
        if (!mounted) return;
        final current = editor.state;
        if (current.busy ||
            current.error != null ||
            !identical(current.plan?.project, current.project)) {
          throw StateError(
            current.error ?? localize(AppString.unablePrepareDrawingSpace),
          );
        }
        final reconciliation = PlaybackReconciliation(
          current,
          playbackScope,
          drawing,
          _bindings.playback.stop,
        );
        subscription ??= editor.stream.listen((s) {
          layerReveal.validate(
            s.scene.id,
            s.selection,
            s.scene.graphics.map((g) => g.id),
          );
          reconciliation.reconcile(
            s,
            preview: preview,
            rangeRevision: _bindings.playback.rangeRevision,
          );
          if (s.error != null) message(s.error!, kind: FeedbackKind.error);
          recoverySave.observe(s.project, launched: launched);
        });
        if (widget.showDemo) {
          // Waiting for the demo plan moves its completion emission before
          // subscription setup. Preserve the initial recovery observation.
          recoverySave.observe(current.project, launched: launched);
        }
    }
  }

  Future<DoodleProject> demo() =>
      (widget.demoProjectBuilder ?? createDefaultDemoProject)();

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
  Widget build(
    BuildContext context,
  ) => BlocBuilder<StartupIntroCubit, StartupIntroState>(
    bloc: intro,
    buildWhen: (before, after) =>
        before.startup != after.startup ||
        before.transitioned != after.transitioned ||
        before.motionDone != after.motionDone,
    builder: (context, opening) {
      if (!opening.transitioned) {
        return Scaffold(
          body: StartupView(
            artwork: startupArtwork,
            motionDone: opening.motionDone,
            preparationReady: opening.ready,
            onMotion: intro.updateMotion,
            error: opening.startup.status == StartupStatus.failed
                ? localize(AppString.startupFailed, {
                    'error': opening.error ?? '',
                  })
                : null,
            onRetry: initialize,
            onBegin: (reduced) =>
                intro.beginPresentation(reduceMotion: reduced),
            onProgress: intro.updateProgress,
            onComplete: intro.completeMotion,
          ),
        );
      }
      if (!startupArtworkReleaseScheduled) {
        startupArtworkReleaseScheduled = true;
        // Images are borrowed by the outgoing painter until this frame ends.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) intro.confirmReadyPresentation();
          unawaited(startupArtwork.dispose());
        });
      }
      return StartupReadyTransition(
        child: _bindings.workspace.editorPresentation(),
      );
    },
  );

  @override
  Widget timeline(EditorState s) {
    return _bindings.timeline.build(s);
  }

  EditorExportController? _exportController;

  @override
  Future<void> export() {
    if (!mounted || !ready || editor.isClosed) return Future<void>.value();
    final controller = _exportController ??= EditorExportController(
      editor: editor,
      art: art,
      renderer: renderer,
      pickerMemory: pickerMemory,
      stop: _bindings.playback.stop,
      onExporting: (value) => setState(() => exporting = value),
      message: (text, kind) => message(text, kind: kind),
    );
    return controller.export(context);
  }

  @override
  Widget library() => _bindings.library.build();
}

import '../../../library/data/built_in_artwork.dart';
import '../../../library/application/use_cases/built_in_artwork_operation.dart';
import '../../../image_elements/application/use_cases/selected_graphic_export.dart';
import '../../../scene_audio/presentation/audio_editor/background_music_dialog.dart';
import '../../../camera_workspace/presentation/camera_editor/camera_effect_dialog.dart';
import '../../../export_session/presentation/export_progress/export_session_progress_dialog.dart';
import '../../../library/application/default_demo_project.dart';
import '../../../export_session/presentation/export/export_error_text.dart';
import '../../../reference_studio/presentation/artwork_separation/artwork_separation_dialog.dart';
import '../../../design_profiles/domain/project_design_profiles.dart';
import '../../../video_director/video_director_feature.dart';
import '../../../video_annotation/data/video_custom_hand_import.dart';
import 'widgets/document_shortcut_scope.dart';
import '../../../../app/lifecycle/application_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/media/application/audio_file_reader.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../video_annotation/presentation/workspace/native_video_workspace.dart';
import '../../../design_system/presentation/widgets/project_ink_palette.dart';
import '../../../project_settings/presentation/project_settings/project_settings_dialog.dart';
import '../../../audio_leveling/presentation/audio_leveling/audio_leveling_dialog.dart';
import '../../../../core/document/domain/export_destination.dart';
import '../../../../core/document/domain/mp4_encoding.dart';
import '../../../platform_export/presentation/platform_destination/platform_export_cubit.dart';
import '../../../platform_export/data/export_delivery.dart';
import '../../../platform_export/presentation/platform_destination/platform_destination_dialog.dart';
import '../../../export_session/presentation/export/widgets/output_version_selector.dart';
import '../../../output_variants/application/use_cases/output_version_operation.dart';
import '../../../../core/document/domain/output_variant.dart';
import '../../../output_variants/domain/output_composition.dart';
import '../../../output_variants/presentation/output_editor/output_dialog.dart';
import 'widgets/editor_tools_actions.dart';
import '../../../scene_audio/presentation/audio_editor/scene_audio_dialog.dart';
import '../../../scene_sync/scene_sync_feature.dart';
import '../../../reference_studio/presentation/artwork_completion/artwork_completion_dialog.dart';
import '../../../home/presentation/home/widgets/home_brand.dart';
import '../../../project_files/data/project_preview_revision.dart';
import '../../../home/presentation/home/home_page.dart';
import '../../../appearance/application/appearance_cubit.dart'
    show AppearancePalette;
import '../../../design_system/presentation/theme/mbsketch_themes.dart';
import '../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../drawing_order/presentation/order_editor/drawing_order_preview.dart';
import '../../../drawing_order/presentation/order_editor/widgets/drawing_order_controls.dart';
import '../../../drawing_order/presentation/order_editor/widgets/drawing_order_overlay.dart';
import '../../application/playback_reconciliation.dart';
import '../../../project_files/application/recovery_save_debounce.dart';
import '../../../design_system/presentation/theme/header_menu_tokens.dart';
import 'widgets/application_header.dart';
import '../../../timeline_view/presentation/timeline/widgets/timeline_range_controls.dart';
import '../../../timeline_view/presentation/timeline/timeline_panel.dart';
import '../../../timeline_view/presentation/timeline/timeline_view_cubit.dart';
import '../../../timeline_view/presentation/timeline/timeline_time_label.dart';
import '../../../timeline_view/application/playback_scope_cubit.dart';
import '../../../timeline_view/presentation/timeline/workspace_split.dart';
import '../../../focus/domain/focus_effect.dart';
import '../../../focus/domain/focus_targets.dart';
import '../../../camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import '../../../camera_workspace/presentation/camera_editor/camera_panel.dart';
import '../../../camera_workspace/presentation/camera_editor/camera_actions.dart';
import '../../../camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import '../../../segment_preview/domain/preview_range.dart';
import '../../../segment_preview/presentation/preview_range/preview_range_dialog.dart';

import 'package:flutter/gestures.dart';

import '../../../../core/document/domain/image_element.dart';
import '../../../image_elements/application/image_import.dart';
import '../../../image_elements/application/use_cases/image_import_operation.dart';
import '../../../image_elements/presentation/image_editor/image_element_dialog.dart';
import '../../../project_files/application/recent_projects_cubit.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../script_studio/application/use_cases/script_scene_result_operation.dart';
import '../../../project_files/application/project_save_cubit.dart';
import '../../../design_system/presentation/context_menu_position.dart';
import '../../../project_files/data/project_file.dart';
import '../../../snapshot/application/scene_snapshot.dart';
import '../../../snapshot/application/snapshot_cubit.dart';
import '../../../drawing/application/drawing_cubit.dart';
import '../../../drawing/domain/drawing_geometry.dart';
import '../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import '../../../drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import '../../../drawing/presentation/element_editor/drawing_element_editor.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../../script_studio/script_studio_feature.dart';
import '../../../library/presentation/library_manager/widgets/library_catalog_grid.dart';
import '../../../library/presentation/library_manager/widgets/library_templates_list.dart';
import '../../../startup/data/startup_intro_audio.dart';
import '../../../startup/data/startup_artwork_assets.dart';
import '../../../startup/data/startup_sound_preferences.dart';
import '../../../startup/application/startup_intro_cubit.dart';
import '../../../image_elements/application/use_cases/svg_batch_import.dart';
import '../../../image_elements/application/use_cases/svg_import.dart';
import '../../../text_editing/application/use_cases/text_operation.dart';
import '../../../library/application/use_cases/template_addition_operation.dart';
import '../../../segment_preview/application/use_cases/preview_start_operation.dart';
import '../../../../core/rendering/library_graphic_validator.dart';
import '../../../library/presentation/library_manager/library_manager.dart';
import '../../../image_elements/presentation/image_editor/svg_import_notice.dart';
import '../../../design_system/presentation/dialog_completion.dart';
import '../../../image_elements/presentation/svg_guide/svg_guide_dialog.dart';
import '../../../design_system/presentation/menus/app_menu.dart';
import 'widgets/project_file_menu.dart';
import '../../../../core/rendering/export_timeline.dart';
import '../../../export_session/presentation/export/export_dialog.dart';
import 'widgets/native_app_menu.dart';
import '../../../app_info/app_info_feature.dart';
import '../../../layers/presentation/layer_panel/layer_reveal_intent.dart';
import '../../../layers/presentation/layer_panel/layers_workspace.dart';
import '../../../layers/domain/layer_operations.dart';
import '../../../layers/presentation/layer_panel/layer_panel_cubit.dart';
import '../../../appearance/application/language_cubit.dart';

import '../../../../l10n/app_strings.dart';
import '../../../library/application/library_cubit.dart';
import '../../../design_system/presentation/branding/brand_logo.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../application/editor_cubit.dart';
import '../../../startup/application/startup_cubit.dart';
import '../../../startup/presentation/startup/startup_view.dart';
import '../../../scene_settings/presentation/scene_settings/scene_settings_dialog.dart';
import '../../../timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import '../../../text_editing/presentation/text_editor/text_editor_dialog.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/graphic_file_export.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/snapping.dart';
import '../../../drawing/data/drawing_favorites_store.dart';
import '../../../drawing/data/drawing_recent_colors_store.dart';
import '../../../drawing/data/drawing_palettes_store.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/media/export_service.dart';
import '../../../export_session/application/export_session_cubit.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../core/media/video_encoder.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class EditorWindow extends StatefulWidget {
  const EditorWindow({
    super.key,
    required this.onTheme,
    this.themeMode = ThemeMode.system,
    this.palette = AppearancePalette.reference,
    this.onPalette,
    this.startupArtwork,
    this.initialStartupSoundEnabled = true,
    this.showDemo = false,
    this.demoProjectBuilder,
    this.onWorkspaceChanged,
    this.readCatalog = readBuiltInArtworkCatalog,
    this.readArtwork = readBuiltInArtwork,
  });
  final Future<List<Map<String, dynamic>>> Function() readCatalog;
  final Future<Graphic> Function(Map<String, dynamic>) readArtwork;
  final ValueChanged<bool>? onWorkspaceChanged;
  final void Function(ThemeMode) onTheme;
  final bool showDemo;
  final Future<DoodleProject> Function()? demoProjectBuilder;
  final ThemeMode themeMode;
  final AppearancePalette palette;
  final ValueChanged<AppearancePalette>? onPalette;
  final StartupArtworkAssets? startupArtwork;
  final bool initialStartupSoundEnabled;
  @override
  State<EditorWindow> createState() => _EditorWindowState();
}

class _EditorWindowState extends State<EditorWindow>
    with SingleTickerProviderStateMixin {
  final store = ProjectStore(), art = ArtworkStore(), audio = AudioPlayback();
  late final projectSave = ProjectSaveCubit(
    saveNew: store.savePrepared,
    update: updateProjectFile,
  );
  StreamSubscription<ProjectSaveState>? saveSubscription;
  final pickerMemory = FilePickerMemory();
  final startupAudio = StartupIntroAudio();
  final startupSoundPreferences = StartupSoundPreferences();
  late final startupArtwork = widget.startupArtwork ?? StartupArtworkAssets();
  late final StartupIntroCubit intro;
  bool startupArtworkReleaseScheduled = false;
  late final EditorCubit editor = EditorCubit(art);
  late final DrawingCubit drawing = DrawingCubit(
    favoritesStore: LocalDrawingFavoritesStore(),
    recentColorsStore: LocalDrawingRecentColorsStore(),
    palettesStore: LocalDrawingPalettesStore(),
  );
  late final renderer = DoodleRenderer(art);
  final waveforms = WaveformRepository();
  late final Ticker ticker = createTicker(tick);
  late final snapshots = SnapshotCubit(
    renderer: renderer,
    save: (name, bytes) => pickerMemory.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: 'image/png',
    ),
  );
  final transform = TransformationController();
  final scaffoldKey = GlobalKey<ScaffoldState>();
  List<Map<String, dynamic>> catalog = [];
  late final LibraryCubit libraryCubit = LibraryCubit(store);
  StreamSubscription<LibraryState>? librarySubscription;
  List<Graphic> get userLibrary => libraryCubit.state.graphics;
  List<Scene> get templates => libraryCubit.state.templates;
  late final recentProjects = RecentProjectsCubit(
    read: store.recent,
    write: store.writeRecentProjects,
    path: store.recentProjectPath,
  );
  DoodleProject? recovery;
  bool launched = false,
      playing = false,
      preview = false,
      exporting = false,
      resize = false,
      rotating = false;
  late final startup = StartupCubit(prepareStartup);
  bool get ready => intro.state.transitioned;
  CameraDraftCubit? cameraDraft;
  Completer<Scene?>? cameraCompletion;
  Timer? cameraTimer;
  final cameraClock = ValueNotifier<double>(0);
  bool cameraPreviewing = false;
  bool cameraEditingModal = false;
  bool? reportedWorkspace;
  BuildContext? cameraModalContext;
  StateSetter? refreshCameraModal;

  void stopCameraPreview() {
    cameraTimer?.cancel();
    cameraTimer = null;
    cameraPreviewing = false;
  }

  void finishCameraDraft({bool save = false, bool remove = false}) {
    final draft = cameraDraft;
    if (draft == null) return;
    final result = save || remove ? draft.result(remove: remove) : null;
    if (save && result == null) return;
    stopCameraPreview();
    final modal = cameraModalContext;
    cameraModalContext = null;
    refreshCameraModal = null;
    if (modal != null && modal.mounted) Navigator.of(modal).pop();
    final completion = cameraCompletion;
    setState(() {
      cameraDraft = null;
      cameraEditingModal = false;
      cameraCompletion = null;
    });
    draft.close();
    if (completion != null && !completion.isCompleted) {
      completion.complete(result);
    }
  }

  Future<Scene?> openCameraDraft(
    Scene scene, {
    CameraMove? original,
    FocusEffect? focus,
    List<String>? targetIds,
    bool modal = false,
  }) async {
    if (cameraDraft != null) finishCameraDraft();
    scaffoldKey.currentState?.closeDrawer();
    scaffoldKey.currentState?.closeEndDrawer();
    stop(resetTime: false);
    drawing.cancel();
    drawingOrder.cancel();
    final state = editor.state;
    final segment = state.plan?.segments
        .where((s) => FocusTargets.sharesArtwork(scene, s.plan))
        .firstOrNull;
    if (segment == null || state.busy) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    final targets =
        targetIds ?? FocusTargets.selection(scene, state.selection).ids;
    final draft = CameraDraftCubit(
      scene: scene,
      settings: state.project.settings,
      sourcePlan: segment.plan,
      original: original,
      focus: focus,
      targets: targets,
      start: (time - segment.contentStart).clamp(0, segment.plan.duration),
    );
    final completion = Completer<Scene?>();
    setState(() {
      cameraDraft = draft;
      cameraEditingModal = modal;
      cameraCompletion = completion;
    });
    if (modal) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) {
            cameraModalContext = ctx;
            refreshCameraModal = refresh;
            return AppDialog.surface(
              child: SizedBox(
                width: 960,
                height: MediaQuery.sizeOf(ctx).height * .8,
                child: Row(
                  children: [
                    SizedBox(width: 320, child: cameraInspector()),
                    Expanded(
                      child: CameraCanvas(
                        draft: draft,
                        renderer: renderer,
                        clock: cameraClock,
                        previewing: cameraPreviewing,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      cameraModalContext = null;
      refreshCameraModal = null;
      if (identical(cameraDraft, draft)) finishCameraDraft();
    }
    final result = await completion.future;
    if (!mounted ||
        scene.id != editor.state.scene.id ||
        !identical(state.project, editor.state.project)) {
      if (mounted && result != null) {
        message(
          'Camera edit discarded because the project changed.',
          kind: FeedbackKind.warning,
        );
      }
      return null;
    }
    return result;
  }

  void previewCameraDraft() {
    final draft = cameraDraft;
    if (draft == null) return;
    if (cameraPreviewing) {
      setState(stopCameraPreview);
      refreshCameraModal?.call(() {});
      return;
    }
    final start = draft.state.focus?.start ?? draft.state.move.start;
    final end = draft.state.focus?.end ?? draft.state.move.end;
    final watch = Stopwatch()..start();
    cameraClock.value = start;
    setState(() => cameraPreviewing = true);
    refreshCameraModal?.call(() {});
    cameraTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final t = start + watch.elapsedMicroseconds / 1e6;
      cameraClock.value = math.min(t, end);
      if (t >= end && mounted) {
        setState(stopCameraPreview);
        refreshCameraModal?.call(() {});
      }
    });
  }

  Widget cameraInspector() => CameraPanel(
    draft: cameraDraft!,
    previewing: cameraPreviewing,
    onCancel: finishCameraDraft,
    onSave: () => finishCameraDraft(save: true),
    onDelete: () => finishCameraDraft(remove: true),
    onPreview: previewCameraDraft,
    onCurrentView: () {
      final scale = transform.value.getMaxScaleOnAxis();
      final center =
          MatrixUtils.transformPoint(
            Matrix4.inverted(transform.value),
            Offset(boardDisplay.width / 2, boardDisplay.height / 2),
          ) /
          boardFit;
      cameraDraft!.frame(center, scale.clamp(.01, 100));
    },
  );
  Future<void> addCameraMovement() async {
    final state = editor.state;
    final updated = await openCameraDraft(state.scene);
    if (updated != null &&
        mounted &&
        identical(state.project, editor.state.project)) {
      editor.replaceScene(updated);
    }
  }

  bool showLibrary = true, showActions = true, snap = true;
  bool toolsDrawerOpen = false;
  final layerReveal = LayerRevealIntent();
  late final layerPanel = LayerPanelCubit(editor, layerReveal);
  late final drawingOrder = DrawingOrderCubit(editor);
  StreamSubscription<DrawingOrderState>? drawingOrderSubscription;
  final previewTime = ValueNotifier<double>(0);
  double get time => previewTime.value;
  set time(double value) => previewTime.value = value;
  double anchorTime = 0;
  int libraryTab = 0, audioSegment = -1;
  String filter = '';
  bool dragging = false;
  Size? boardGestureViewport;
  bool boardGestureInterrupted = false;
  final selectionDrag = SelectionDrag();
  ResizeHandle? activeResizeHandle;
  Offset? rotationCenter;
  double? rotationPointerAngle;
  double? guideX, guideY;
  double boardFit = 1;
  Size boardDisplay = const Size(960, 540);
  late final recoverySave = RecoverySaveDebounce(
    save: store.autosave,
    onError: (error) => message(
      localize(AppString.recoverySaveFailed, {'error': error.toString()}),
    ),
  );
  AppLifecycleListener? exitListener;
  late final ApplicationExitReview applicationExit;
  final nativeCommandScope = NativeCommandScopeCubit();
  final videoAudioReader = AudioFileReader(WaveformRepository());
  bool videoWorkspaceOpen = false;
  StreamSubscription<EditorState>? subscription;
  ProjectPlan? previewPlan;
  final playbackScope = PlaybackScopeCubit();
  late final previewStart = PreviewStartOperation(editor, playbackScope, audio);
  StreamSubscription<PlaybackScopeState>? scopeSubscription;
  @override
  void initState() {
    super.initState();
    intro = StartupIntroCubit(
      startup: startup,
      audio: startupAudio,
      soundEnabled: widget.initialStartupSoundEnabled,
      saveSoundEnabled: startupSoundPreferences.save,
    );
    applicationExit = ApplicationExitReview(primary: mayClose);
    exitListener = AppLifecycleListener(
      onExitRequested: () async {
        if (exporting) return AppExitResponse.cancel;
        return await applicationExit.request()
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
      if (order.stale && preview) stop();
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
          stop,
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
            rangeRevision: rangeRevision,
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
    final exportClosing = _activeExportSession?.close();
    stopCameraPreview();
    cameraClock.dispose();
    cameraDraft?.close();
    if (cameraCompletion != null && !cameraCompletion!.isCompleted) {
      cameraCompletion!.complete(null);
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
    applicationExit.close();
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

  String localizeMessage(String key, [Map<String, Object> args = const {}]) =>
      mounted ? context.localizeMessage(key, args) : key;

  String localize(AppString message, [Map<String, Object> args = const {}]) =>
      message.resolve(
        mounted ? context.l10n : lookupAppLocalizations(const Locale('en')),
        args,
      );

  void message(
    String text, {
    FeedbackKind kind = FeedbackKind.info,
    String? id,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    AppFeedback.show(
      context,
      text.split('\n').map((line) => localizeMessage(line)).join('\n'),
      kind: kind,
      id: id,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  Future<void> guarded(Future<void> Function() operation) async {
    try {
      await operation();
    } catch (e) {
      message(
        e is FormatException ? e.message.toString() : e.toString(),
        kind: FeedbackKind.error,
      );
    }
  }

  Future<bool> mayClose() async {
    if (!mounted || editor.isClosed || projectSave.state.saving) return false;
    final epoch = editor.documentEpoch;
    bool current() =>
        mounted && !editor.isClosed && editor.documentEpoch == epoch;
    if (!launched || !editor.dirty) return true;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<String>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (ctx) => AppDialog.alert(
        title: AppText(ctx.l10n.unsavedChanges),
        content: AppText(ctx.l10n.saveProjectBeforeClosing),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: AppText(ctx.l10n.cancel),
          ),
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: AppText(ctx.l10n.discard),
          ),
          AppButton.elevated(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: AppText(ctx.l10n.save),
          ),
        ],
      ),
    );
    final popped = navigator.push(route);
    // TransitionRoute.completed also settles if its Navigator is disposed,
    // unlike the popped Future alone. Keep the owner's dialog lifetime bounded.
    final result = await waitForDialogCompletion(route, popped);
    if (!current()) return false;
    if (result == 'discard') return true;
    if (result == 'save') {
      final saved = await save();
      return current() && saved && !editor.dirty;
    }
    return false;
  }

  Future<void> openVideoWorkspace() async {
    if (videoWorkspaceOpen || exporting || !ready) return;
    setState(() => videoWorkspaceOpen = true);
    stop(resetTime: false);
    try {
      await audio.pause();
      if (!mounted) return;
      await openNativeVideoWorkspace(
        context,
        library: libraryCubit,
        catalog: catalog,
        audioReader: videoAudioReader,
        registerAppExit: applicationExit.registerWorkspace,
        registerNativeCommands: nativeCommandScope.register,
        importCustomHand: () async {
          final file = await pickBytes(
            ['png'],
            memory: pickerMemory,
            location: PickerLocation.image,
          );
          return file == null ? null : prepareVideoCustomHand(file.$2);
        },
        pickAudio: () async {
          final file = await pickerMemory.pickFile(
            PickerLocation.audio,
            extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
          );
          if (file == null) return null;
          return SceneAudioFile(
            file.name,
            file.readAsBytes,
            size: await file.length(),
          );
        },
      );
    } finally {
      if (mounted) setState(() => videoWorkspaceOpen = false);
    }
  }

  Future<void> newProject() async {
    if (!await mayClose() || !mounted) return;
    final name = await textDialog('New Project', 'Untitled Project');
    if (name == null) return;
    stop();
    projectSave.attach();
    editor.load(DoodleProject(title: name));
    setState(() => launched = true);
  }

  Future<void> openProject() async {
    if (!await mayClose()) return;
    final project = await store.open(
      knownContents: projectSave.state.contents,
      shareMediaFrom: editor.state.project,
    );
    if (project == null) return;
    stop();
    projectSave.attach(path: store.openedPath, contents: store.openedContents);
    editor.load(project);
    setState(() => launched = true);
    if (store.importWarnings.isNotEmpty) {
      message(store.importWarnings.join("\n"));
    }
  }

  Future<bool> save({bool asCopy = false}) async {
    if (!mounted || projectSave.isClosed || projectSave.state.saving) {
      return false;
    }
    final epoch = editor.documentEpoch;
    final session = projectSave.session;
    final operation = projectSave.operation + 1;
    final notice = 'project-save:$session:$operation';
    bool current() =>
        mounted &&
        !editor.isClosed &&
        editor.documentEpoch == epoch &&
        !projectSave.isClosed &&
        projectSave.session == session &&
        projectSave.operation == operation;
    final snapshot = editor.state.project;
    final updating = projectSave.state.canUpdate && !asCopy;
    try {
      message('Saving project…', kind: FeedbackKind.progress, id: notice);
      final receipt = await projectSave.saveWithReceipt(
        snapshot,
        asCopy: asCopy,
      );
      if (!current() || !projectSave.isCurrent(receipt)) {
        if (mounted) AppFeedback.dismiss(context, notice);
        return false;
      }
      if (!receipt.saved) {
        if (mounted) AppFeedback.dismiss(context, notice);
        return false;
      }
      editor.saved(snapshot);
      message(
        updating ? 'Project updated' : 'Project saved',
        kind: FeedbackKind.success,
        id: notice,
      );
      try {
        await store.remember(snapshot, path: receipt.path);
        if (!await recentProjects.load() && current()) {
          message(
            'Project saved, but the recent projects list could not be updated.',
          );
        }
      } catch (_) {
        if (!current()) {
          if (mounted) AppFeedback.dismiss(context, notice);
          return false;
        }
        message(
          'Project saved, but the recent projects list could not be updated.',
        );
      }
      if (!current()) {
        if (mounted) AppFeedback.dismiss(context, notice);
        return false;
      }
      return true;
    } catch (e) {
      if (!current()) {
        if (mounted) AppFeedback.dismiss(context, notice);
        return false;
      }
      message(
        e is PlatformException && e.message != null
            ? e.message!
            : e is FormatException
            ? e.message
            : 'Could not update the project. Reopen the file or save a new copy.',
        kind: FeedbackKind.error,
        id: notice,
      );
      return false;
    }
  }

  PreviewRange? get previewRange => playbackScope.state.range;
  int? rangeRevision;

  void stop({bool resetTime = true}) {
    previewStart.invalidate();
    ticker.stop();
    unawaited(audio.pause());
    if (mounted) {
      setState(() {
        playing = false;
        preview = false;
        if (resetTime) time = 0;
        previewPlan = null;
        rangeRevision = null;
      });
    }
  }

  void choosePlaybackScope(PlaybackScope mode) {
    stop(resetTime: false);
    final s = editor.state;
    playbackScope.choose(mode, s.scene.id, s.selection);
  }

  Future<void> startPreview({
    bool sceneOnly = false,
    PreviewRange? range,
    ProjectPlan? temporaryPlan,
    bool Function()? temporaryIsCurrent,
  }) async {
    if (cameraDraft != null) return;
    if (sceneOnly) choosePlaybackScope(PlaybackScope.scene);
    if (range != null) {
      choosePlaybackScope(PlaybackScope.selection);
      playbackScope.adjust(range);
    }
    if (exporting) return;
    final request = previewStart.begin(
      planOverride: temporaryPlan,
      isCurrent: temporaryIsCurrent,
    );
    if (request == null) return;
    final plan = request.plan, scope = request.scope;
    ticker.stop();
    if (playing) setState(() => playing = false);
    await request.pauseAudio();
    if (!request.isCurrent) return;
    drawing.cancel();
    previewPlan = plan;
    setState(() {
      rangeRevision = editor.state.revision;
      preview = true;
      time = scope.startAt(time);
      playing = true;
      anchorTime = time;
      final index = plan.indexAt(time);
      audioSegment =
          index * 2 + (time >= plan.segments[index].contentStart ? 1 : 0);
    });
    ticker.start();
    await audio.seek(plan, time, true);
  }

  Future<void> previewSelectedSegment() async {
    choosePlaybackScope(PlaybackScope.selection);
    await startPreview();
  }

  Future<void> adjustPreviewRange() async {
    final plan = editor.state.plan, initial = previewRange;
    if (plan == null ||
        initial == null ||
        playbackScope.state.mode != PlaybackScope.selection) {
      return;
    }
    final scope = playbackScope.state;
    final wasPlaying = playing;
    if (playing) togglePlay();
    final sceneIndex = plan.segments.indexWhere(
      (s) => s.plan.scene.id == scope.sceneId,
    );
    final range = await showDialog<PreviewRange>(
      context: context,
      builder: (_) => PreviewRangeDialog(
        plan: plan,
        sceneIndex: sceneIndex,
        selection: scope.ids,
        initial: initial,
        resolveMargins: playbackScope.withMargins,
        showMargins:
            scope.target == PlaybackTarget.graphics ||
            scope.target == PlaybackTarget.camera,
      ),
    );
    if (!mounted ||
        !identical(editor.state.plan, plan) ||
        scope != playbackScope.state) {
      return;
    }
    if (range != null) {
      playbackScope.adjust(range);
      time = range.start;
      if (preview) seek(range.start);
    }
    if (wasPlaying && !playing) togglePlay();
  }

  Future<Scene?> editFocus(
    Scene scene,
    List<String> targetIds, {
    FocusEffect? original,
  }) async {
    final state = editor.state;
    final scenePlan = state.plan?.segments
        .where(
          (segment) =>
              identical(segment.plan.scene, scene) ||
              (original != null &&
                  FocusTargets.sharesArtwork(scene, segment.plan)),
        )
        .firstOrNull
        ?.plan;
    if (state.busy ||
        scenePlan == null ||
        !identical(state.plan?.project, state.project)) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    final defaultStart =
        original?.start ??
        FocusTargets(scene, targetIds).defaultStart(scenePlan);
    final effect =
        original ??
        FocusEffect.selection(
          id: newId(),
          targetIds: targetIds,
          start: defaultStart,
        );
    return openCameraDraft(scene, focus: effect, targetIds: targetIds);
  }

  Future<void> focusSelectedElement() async {
    final state = editor.state;
    final targets = FocusTargets.selection(state.scene, state.selection);
    if (!targets.canRefresh) {
      throw const FormatException('Select at least one visible element.');
    }
    final existing = state.scene.cameras
        .where(FocusEffect.isFirst)
        .map(FocusEffect.of)
        .whereType<FocusEffect>()
        .where(
          (f) =>
              f.targetIds.length == targets.ids.length &&
              f.targetIds.every(targets.ids.contains),
        )
        .firstOrNull;
    final updated = await editFocus(
      state.scene,
      targets.ids,
      original: existing,
    );
    if (updated != null &&
        mounted &&
        identical(state.project, editor.state.project)) {
      editor.replaceScene(updated);
    }
  }

  Future<Scene?> editCameraEffect(Scene scene, CameraMove camera) async {
    final focus = FocusEffect.of(camera);
    if (focus != null) {
      return editFocus(scene, focus.targetIds, original: focus);
    }
    return openCameraDraft(scene, original: camera);
  }

  void tick(Duration elapsed) {
    final plan = previewPlan;
    if (plan == null) return;
    final next = math.min(
      previewRange?.end ?? plan.duration,
      anchorTime + elapsed.inMicroseconds / 1e6,
    );
    final range = previewRange;
    if (range != null && range.loop && next >= range.end) {
      ticker.stop();
      anchorTime = range.start;
      time = range.start;
      final index = plan.indexAt(range.start);
      audioSegment =
          index * 2 +
          (range.start >= plan.segments[index].contentStart ? 1 : 0);
      audio
          .seek(plan, range.start, true)
          .catchError(
            (Object e) =>
                message(localize(AppString.audio, {'error': e.toString()})),
          );
      ticker.start();
      return;
    }
    time = next;
    audio.updateDrawingGain(next);
    unawaited(
      audio
          .updateNarration(plan, next)
          .catchError(
            (Object e) =>
                message(localize(AppString.audio, {'error': e.toString()})),
          ),
    );
    final i = plan.indexAt(next);
    final segment = plan.segments[i];
    final key = i * 2 + (next >= segment.contentStart ? 1 : 0);
    if (key != audioSegment) {
      audioSegment = key;
      audio
          .seek(plan, next, true)
          .catchError(
            (Object e) =>
                message(localize(AppString.audio, {'error': e.toString()})),
          );
    }
    if (next >= (previewRange?.end ?? plan.duration)) {
      ticker.stop();
      audio.pause();
      setState(() => playing = false);
    }
  }

  void togglePlay() {
    if (!preview) {
      guarded(() => startPreview());
      return;
    }
    if (playing) {
      ticker.stop();
      audio.pause();
      setState(() => playing = false);
    } else {
      time = playbackScope.state.startAt(time);
      anchorTime = time;
      ticker.start();
      setState(() => playing = true);
      audio
          .seek(previewPlan!, time, true)
          .catchError(
            (Object e) =>
                message(localize(AppString.audio, {'error': e.toString()})),
          );
    }
  }

  void seek(double value) {
    final plan = previewPlan ?? editor.state.plan;
    if (plan == null) return;
    value = value.clamp(0, plan.duration).toDouble();
    ticker.stop();
    final range = previewRange;
    if (playing &&
        range != null &&
        (value < range.start || value >= range.end)) {
      playing = false;
    }
    setState(() {
      time = value;
      anchorTime = value;
    });
    audio
        .seek(plan, value, playing)
        .catchError(
          (Object e) =>
              message(localize(AppString.audio, {'error': e.toString()})),
        );
    if (playing) ticker.start();
  }

  Future<void> importLibrarySvgs() async {
    final files = await pickerMemory.pickFiles(
      PickerLocation.svg,
      extensions: ['svg'],
    );
    if (files.isEmpty) return;
    final result = await prepareSvgBatch([
      for (final file in files) SvgImportFile(file.name, file.readAsBytes),
    ], art);
    if (result.graphics.isNotEmpty) {
      await libraryCubit.addGraphics(result.graphics);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AppDialog.alert(
        title: AppText(ctx.l10n.svgImportResults),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  localize(AppString.importedGraphics, {
                    'count': result.graphics.length,
                  }),
                ),
                if (result.failed.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AppText(ctx.l10n.couldNotImportFiles),
                  for (final name in result.failed) AppText(name),
                ],
                if (result.warnings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AppText(ctx.l10n.previewGraphicsBeforeExporting),
                  for (final name in result.warnings) AppText(name),
                ],
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx),
            child: AppText(ctx.l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> importImage() async {
    final projectId = editor.state.project.id, sceneId = editor.state.scene.id;
    final file = await pickBytes(
      ['png', 'jpg', 'jpeg'],
      memory: pickerMemory,
      location: PickerLocation.image,
    );
    if (file == null || !mounted) return;
    await ImageImportOperation(ImageImport(art), editor).run(
      file.$1,
      file.$2,
      projectId: projectId,
      sceneId: sceneId,
      isOpen: () => mounted,
      beforeAdd: () {
        if (preview) stop();
      },
    );
  }

  Future<void> imageSettings(Graphic graphic) async {
    final projectId = editor.state.project.id, sceneId = editor.state.scene.id;
    final result = await showDialog<Graphic>(
      context: context,
      builder: (_) => ImageElementDialog(graphic: graphic, artworks: art),
    );
    if (result == null ||
        !mounted ||
        editor.state.project.id != projectId ||
        editor.state.scene.id != sceneId) {
      return;
    }
    if (!editor.state.scene.graphics.any((g) => g.id == graphic.id)) return;
    editor.updateGraphic(result);
  }

  Future<void> importSvg({bool addToScene = true}) async {
    final target = SvgImportTarget(editor, () => mounted);
    try {
      final file = await pickBytes(
        ['svg'],
        memory: pickerMemory,
        location: PickerLocation.svg,
      );
      if (file == null) return;
      final warnings = await SvgImport(
        art,
        libraryCubit,
        editor,
      ).run(file.$1, file.$2, target, addToScene: addToScene);
      if (warnings == null || !mounted) return;
      final notice = svgImportNotice(warnings);
      if (notice != null) message(notice);
    } finally {
      await target.dispose();
    }
  }

  Future<void> addAsset(Map<String, dynamic> item) =>
      BuiltInArtworkOperation(editor, read: widget.readArtwork).run(item);

  Future<void> textEditor([Graphic? existing]) async {
    final target = TextOperationTarget(editor, existing, () => mounted);
    try {
      final g = await showDialog<Graphic>(
        context: context,
        builder: (_) => TextEditorDialog(
          graphic: existing ?? Graphic(text: '', fontSize: 20),
          editing: existing != null,
          pickFont: () => pickBytes(
            ['ttf', 'otf'],
            memory: pickerMemory,
            location: PickerLocation.font,
          ),
        ),
      );
      final result = await TextOperation(art, editor).run(g, target);
      if (result.status == TextOperationStatus.conflict) {
        message(
          'This text changed or was removed. Reopen it to edit the latest version.',
        );
      } else if (result.warnings.isNotEmpty) {
        message(result.warnings.join('\n'));
      }
    } finally {
      await target.dispose();
    }
  }

  Future<void>? _exportFlow;

  Future<void> export() {
    if (!mounted || !ready || editor.isClosed) return Future<void>.value();
    final pending = _exportFlow;
    if (pending != null) return pending;
    // Install the lifetime before any picker, preparation or encoder callback
    // can run. Every caller shares the complete chooser/preparation/batch flow.
    final epoch = editor.documentEpoch;
    return _exportFlow = Future<void>(() => _runExportFlow(epoch))
        .catchError((Object error, StackTrace stack) {
          if (mounted && !editor.isClosed && editor.documentEpoch == epoch) {
            Error.throwWithStackTrace(error, stack);
          }
        })
        .whenComplete(() {
          _exportFlow = null;
        });
  }

  Future<void> _runExportFlow(int epoch) async {
    bool current() =>
        mounted && !editor.isClosed && editor.documentEpoch == epoch;
    if (!mounted || !current()) return;
    final source = editor.state.project;
    var plan = editor.state.plan;
    if (plan != null && !identical(plan.project, source)) {
      plan = await ProjectPlan.build(source, art);
      if (!mounted || !current()) return;
    }
    if (plan == null || plan.duration <= 0) {
      message('Add a graphic before exporting.');
      return;
    }
    final sourceDuration =
        exportFrameCount(plan) / source.settings.videoRate.fps;
    final lastFormat = await pickerMemory.lastExportFormat();
    if (!mounted || !current()) return;
    var generalFormat = lastFormat;
    OutputVariant? output;
    bool batch = false;
    final batchIds = <String>{''};
    final deliverySession = PlatformExportCubit();
    String? format;
    try {
      final navigator = Navigator.of(context, rootNavigator: true);
      final chooser = DialogRoute<String>(
        context: context,
        themes: InheritedTheme.capture(from: context, to: navigator.context),
        builder: (_) => BlocProvider.value(
          value: deliverySession,
          child: StatefulBuilder(
            builder: (ctx, refresh) =>
                BlocBuilder<PlatformExportCubit, PlatformExportState>(
                  builder: (ctx, deliveryState) => deliveryState.platforms
                      ? PlatformDestinationDialog(
                          project: editor.state.project,
                          duration: sourceDuration,
                          mp4: supportsMp4,
                          onPrepare: (destination, binding) async {
                            stop();
                            final result = await showOutputPreparation(
                              ctx,
                              editor,
                              art,
                              existing:
                                  binding.variant ??
                                  (binding.original
                                      ? fitOutput(
                                          editor.state.project,
                                          destination.width,
                                          destination.height,
                                          name: destination.title,
                                        )
                                      : null),
                              initialWidth: destination.width,
                              initialHeight: destination.height,
                            );
                            if (ctx.mounted && result != null) {
                              deliverySession.choose(
                                destination.sizeKey,
                                result.id,
                              );
                              refresh(() {});
                            }
                            return result != null;
                          },
                        )
                      : ExportDialog(
                          headerControls: const ExportModeSwitch(),
                          settings: output == null
                              ? source.settings
                              : source.settings.copyWith(
                                  videoWidth: output!.width,
                                  videoHeight: output!.height,
                                ),
                          projectTitle: source.title,
                          duration: sourceDuration,
                          mp4: supportsMp4,
                          proRes: supportsProRes,
                          initialFormat: generalFormat,
                          onFormatChanged: (value) => generalFormat = value,
                          canExport: batch
                              ? batchIds.isNotEmpty
                              : output == null ||
                                    output!.sourceRevision ==
                                        outputRevision(editor.state.project),
                          outputControls: OutputVersionSelector(
                            project: editor.state.project,
                            output: output,
                            batch: batch,
                            batchIds: batchIds,
                            onSelect: (id) => refresh(
                              () => output = id == ''
                                  ? null
                                  : editor.state.project.outputVariants
                                        .where((v) => v.id == id)
                                        .firstOrNull,
                            ),
                            onRemove: () {
                              final id = output!.id;
                              OutputVersionOperation(editor).remove(id);
                              refresh(() {
                                batchIds.remove(id);
                                output = null;
                              });
                            },
                            onBatch: (v) => refresh(() => batch = v),
                            onBatchItem: (id, v) => refresh(
                              () => v ? batchIds.add(id) : batchIds.remove(id),
                            ),
                            onPrepare: () async {
                              stop();
                              final result = await showOutputPreparation(
                                ctx,
                                editor,
                                art,
                                existing: output,
                              );
                              if (ctx.mounted && result != null) {
                                refresh(() => output = result);
                              }
                            },
                          ),
                        ),
                ),
          ),
        ),
      );
      final popped = navigator.push(chooser);
      format = await waitForDialogCompletion(chooser, popped);
    } finally {
      await deliverySession.close();
    }
    if (format == null || !current()) return;
    final snapshot = editor.state.project;
    if (format == 'platform') {
      try {
        final deliveries = resolveDeliveries(
          snapshot,
          ExportDestination.all.where(
            (d) => deliverySession.state.selected.contains(d.id),
          ),
          sourceDuration,
          preferred: deliverySession.state.preferred,
        );
        for (final delivery in deliveries) {
          final selectedPlan = await ProjectPlan.build(
            delivery.project(snapshot),
            art,
          );
          if (!current() ||
              !await _exportPreparedPlan(
                selectedPlan,
                'mp4',
                encoding: delivery.destination.encoding(snapshot.settings),
              )) {
            return;
          }
        }
      } on OutputValidationFailure catch (e) {
        if (mounted) {
          message(context.localizeMessage(e.message), kind: FeedbackKind.error);
        }
      }
      return;
    }
    final targets = batch ? batchIds.toList() : [output?.id ?? ''];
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
        if (!mounted || !current()) return;
        message(context.localizeMessage(e.message), kind: FeedbackKind.error);
        return;
      }
      if (!mounted || !current()) return;
      if (!await _exportPreparedPlan(selectedPlan, format)) return;
    }
  }

  ExportSessionCubit? _activeExportSession;

  Future<bool> _exportPreparedPlan(
    ProjectPlan plan,
    String format, {
    Mp4Encoding? encoding,
  }) async {
    if (!mounted || _activeExportSession != null) return false;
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
    setState(() => exporting = true);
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
      if (mounted) setState(() => exporting = false);
    }
    final state = session.state;
    if (state.succeeded) {
      message(
        state.delivery?.kind == ExportDeliveryKind.downloadStarted
            ? 'Export download started'
            : 'Export saved',
        kind: FeedbackKind.success,
      );
    } else if (state.phase == ExportSessionPhase.cancelled) {
      if (state.cancelRequested || state.error is ExportCancelled) {
        message('Export cancelled');
      }
    } else if (state.error != null) {
      message(exportErrorText(state.error!), kind: FeedbackKind.error);
    }
    if (state.cleanupError != null) {
      message(
        'Temporary export files could not be removed.',
        kind: FeedbackKind.warning,
      );
    }
    if (state.delivery?.preferenceError != null) {
      message(
        'Export preferences could not be saved.',
        kind: FeedbackKind.warning,
      );
    }
    return state.succeeded;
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
      return StartupReadyTransition(child: editorPresentation());
    },
  );

  Widget editorPresentation() {
    // These consumers do not depend on layer selection. Keep their widget
    // identity within this presentation build; owner setState/theme changes
    // still create fresh content, and timeline document/scope inputs invalidate.
    final libraryPanel = library();
    EditorState? timelineState;
    Widget? timelinePanel;
    return BlocBuilder<EditorCubit, EditorState>(
      bloc: editor,
      builder: (context, s) {
        final previous = timelineState;
        if (launched &&
            (previous == null ||
                !identical(previous.project, s.project) ||
                !identical(previous.plan, s.plan) ||
                previous.sceneIndex != s.sceneIndex ||
                previous.busy != s.busy)) {
          timelinePanel = timeline(s);
          timelineState = s;
        }
        if (reportedWorkspace != launched) {
          reportedWorkspace = launched;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onWorkspaceChanged?.call(launched);
          });
        }
        final content = Scaffold(
          key: scaffoldKey,
          drawer: SizedBox(width: 300, child: Drawer(child: libraryPanel)),
          onEndDrawerChanged: (open) => setState(() => toolsDrawerOpen = open),
          endDrawer: SizedBox(
            width: 310,
            child: Drawer(child: actions(s, revealVisible: toolsDrawerOpen)),
          ),
          body: SafeArea(
            child: Column(
              children: [
                topBar(s),
                Expanded(
                  child: !launched
                      ? launch()
                      : editorBody(
                          s,
                          libraryPanel: libraryPanel,
                          timelinePanel: timelinePanel!,
                        ),
                ),
              ],
            ),
          ),
        );
        // Draft choices update native command availability without rebuilding the
        // cached document presentation or moving its focus attachments.
        return BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
          bloc: drawingOrder,
          builder: (_, _) {
            final primary = nativeCommands(s);
            return BlocBuilder<
              NativeCommandScopeCubit,
              NativeCommandScopeState
            >(
              bloc: nativeCommandScope,
              builder: (_, scope) => NativeAppMenu(
                commands: scope.active
                    ? {
                        ...scope.commands,
                        'About MBSketch': primary['About MBSketch'],
                        'What’s New': primary['What’s New'],
                      }
                    : primary,
                commandScopeActive: scope.active ? true : null,
                child: content,
              ),
            );
          },
        );
      },
    );
  }

  Map<String, VoidCallback?> nativeCommands(EditorState s) {
    final available = ready && !exporting && !s.busy;
    final editing =
        available && launched && !preview && !drawingOrder.state.active;
    final selected = s.scene.graphics
        .where((g) => s.selection.contains(g.id))
        .toList();
    final mutable = selected.any((g) => !g.locked);
    VoidCallback run(Future<void> Function() action) =>
        () => guarded(action);
    return {
      'About MBSketch': available
          ? run(() => AppInfoFeature.open(context))
          : null,
      'What’s New': available
          ? run(
              () => AppInfoFeature.open(
                context,
                destination: AppInfoDestination.history,
              ),
            )
          : null,
      'New Project': available ? run(newProject) : null,
      'Open Project': available ? run(openProject) : null,
      if (nativeVideoWorkspaceSupported)
        'Video annotation': available && !videoWorkspaceOpen
            ? run(openVideoWorkspace)
            : null,
      'Save Project': editing && !projectSave.state.saving
          ? run(() async {
              await save();
            })
          : null,
      'Save a New Copy': editing && !projectSave.state.saving
          ? run(() async {
              await save(asCopy: true);
            })
          : null,
      'Close Project': available && launched
          ? run(() async {
              if (await mayClose() && mounted) {
                stop();
                setState(() => launched = false);
              }
            })
          : null,
      'Project Settings': editing ? run(projectSettings) : null,
      'Scene Settings': editing ? run(sceneSettings) : null,
      'Synchronize scene with narration': editing && !kIsWeb
          ? run(synchronizeScene)
          : null,
      'Unify narration loudness': editing && supportsLoudnessLeveling
          ? run(levelNarration)
          : null,
      'Export': editing ? run(export) : null,
      'Undo': available && launched && drawingOrder.state.active
          ? drawingOrder.state.canUndo
                ? () => editDrawingOrder(drawingOrder.undoChoice)
                : null
          : editing && editor.canUndo
          ? editor.undo
          : null,
      'Redo': editing && editor.canRedo ? editor.redo : null,
      'Copy': editing && selected.isNotEmpty
          ? () {
              editor.copy();
              setState(() {});
            }
          : null,
      'Cut': editing && mutable ? editor.cut : null,
      'Paste': editing && editor.canPaste ? editor.paste : null,
      'Select All': editing && s.scene.graphics.isNotEmpty
          ? selectAllWithoutReveal
          : null,
      'Duplicate': editing && selected.isNotEmpty ? editor.duplicate : null,
      'Delete': cameraDraft != null
          ? cameraDraft!.originalId != null ||
                    cameraDraft!.originalFocusId != null
                ? () => finishCameraDraft(remove: true)
                : null
          : editing && mutable
          ? editor.deleteSelection
          : null,
      'Group':
          editing && selected.length > 1 && selected.every((g) => !g.locked)
          ? editor.group
          : null,
      'Ungroup': editing && selected.any((g) => g.groupId != null && !g.locked)
          ? editor.ungroup
          : null,
      'Zoom In': editing ? () => zoom(1.25) : null,
      'Zoom Out': editing ? () => zoom(.8) : null,
      'Zoom to Fit': editing
          ? () => transform.value = Matrix4.identity()
          : null,
      'Zoom to Selection': editing && selected.isNotEmpty
          ? () => zoomToSelection(s)
          : null,
      'Preview': editing ? run(() => startPreview()) : null,
      'Stop Preview': preview && !exporting ? stop : null,
      for (final mode in ThemeMode.values)
        mode.name: available ? () => widget.onTheme(mode) : null,
      'English': available
          ? run(() => context.read<LanguageCubit>().setLanguage('en'))
          : null,
      'العربية': available
          ? run(() => context.read<LanguageCubit>().setLanguage('ar'))
          : null,
    };
  }

  Widget topBar(EditorState s) {
    if (!launched) {
      return LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < HeaderMenuTokens.compactBreakpoint;
          return Material(
            elevation: 1,
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: compact
                        ? const BrandLogo(
                            size: HeaderMenuTokens.compactWordmarkWidth,
                          )
                        : const SizedBox(width: 110, child: HomeBrand()),
                  ),
                  ...headerMenus(s, compact: compact, width: box.maxWidth),
                  const Spacer(),
                ],
              ),
            ),
          );
        },
      );
    }
    return BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
      bloc: drawingOrder,
      buildWhen: (before, after) =>
          before.active != after.active || before.canUndo != after.canUndo,
      builder: (_, _) {
        final commands = nativeCommands(s);
        return ApplicationHeader(
          title: s.project.title,
          brandBuilder: (compact) => BrandLogo(
            size: compact
                ? HeaderMenuTokens.compactWordmarkWidth
                : HeaderMenuTokens.editorWordmarkWidth,
          ),
          menuBuilder: (compact, width) =>
              headerMenus(s, compact: compact, width: width),
          actionGroups: [
            [
              HeaderAction(
                label: context.l10n.undo,
                icon: Icons.undo_rounded,
                onPressed: commands['Undo'],
              ),
              HeaderAction(
                label: context.l10n.redo,
                icon: Icons.redo_rounded,
                onPressed: commands['Redo'],
              ),
            ],
            [
              HeaderAction(
                label: context.l10n.sceneSettings,
                size: HeaderActionSize.wide,
                icon: Icons.settings_outlined,
                onPressed: commands['Scene Settings'],
              ),
              HeaderAction(
                label: context.l10n.projectSettings,
                size: HeaderActionSize.wide,
                icon: Icons.tune_rounded,
                onPressed: commands['Project Settings'],
              ),
            ],
            [
              HeaderAction(
                label: context.l10n.save,
                tooltip: projectSave.state.saving
                    ? 'Saving project…'
                    : projectSave.state.canUpdate
                    ? 'Update Project'
                    : 'Save Project',
                icon: Icons.save_outlined,
                onPressed: commands['Save Project'],
              ),
              HeaderAction(
                label: context.l10n.preview,
                icon: Icons.play_arrow_rounded,
                onPressed: cameraDraft == null ? commands['Preview'] : null,
              ),
              HeaderAction(
                label: context.l10n.exportLabel,
                icon: Icons.file_upload_outlined,
                onPressed: cameraDraft == null ? commands['Export'] : null,
              ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> headerMenus(
    EditorState s, {
    required bool compact,
    required double width,
  }) => [
    if (!launched)
      AppMenuButton<String>(
        tooltip: localize(AppString.language),
        icon: const Icon(Icons.language),
        onSelected: (code) =>
            guarded(() => context.read<LanguageCubit>().setLanguage(code)),
        itemBuilder: (_) => [
          AppMenuItem(
            value: 'en',
            selected: context.read<LanguageCubit>().state.code == 'en',
            child: const AppText('English'),
          ),
          AppMenuItem(
            value: 'ar',
            selected: context.read<LanguageCubit>().state.code == 'ar',
            child: const AppText('العربية'),
          ),
        ],
      ),
    ProjectFileMenu(
      compact: width < HeaderMenuTokens.compactBreakpoint,
      isLaunched: () => launched,
      isSaving: () => projectSave.state.saving,
      canUpdate: () => projectSave.state.canUpdate,
      onSelected: (v) => guarded(() async {
        switch (v) {
          case 'new':
            await newProject();
          case 'open':
            await openProject();
          case 'save':
            await save();
          case 'saveCopy':
            await save(asCopy: true);
          case 'close':
            if (await mayClose()) {
              stop();
              setState(() => launched = false);
            }
        }
      }),
    ),
    if (launched)
      AppMenuButton<String>(
        tooltip: localize(AppString.edit),
        onSelected: editAction,
        itemBuilder: (_) => [
          for (final e in [
            ('undo', 'Undo'),
            ('redo', 'Redo'),
            ('copy', 'Copy Graphic'),
            ('cut', 'Cut Graphic'),
            ('paste', 'Paste Graphic'),
            ('completeArtwork', 'Complete selected artwork with AI'),
            ('separateArtwork', 'Separate elements for independent timing'),
            ('duplicate', 'Duplicate'),
            ('group', 'Group'),
            ('ungroup', 'Ungroup'),
            ('delete', 'Delete'),
          ])
            AppMenuItem(
              value: e.$1,
              enabled:
                  (e.$1 != 'completeArtwork' && e.$1 != 'separateArtwork') ||
                  (!s.busy && !completingArtwork && s.selection.isNotEmpty),
              child: AppText(localizeMessage(e.$2)),
            ),
        ],
        icon: width < HeaderMenuTokens.compactBreakpoint
            ? const Icon(Icons.edit_outlined)
            : null,
        child: width < HeaderMenuTokens.compactBreakpoint
            ? null
            : Padding(
                padding: HeaderMenuTokens.labelPadding,
                child: AppText(context.l10n.edit),
              ),
      ),
    AppMenuButton<Object>(
      tooltip: localize(AppString.view),
      onSelected: (value) {
        if (value == 'startupSound') {
          unawaited(intro.setSoundEnabled(!intro.state.soundEnabled));
        } else if (value is ThemeMode) {
          widget.onTheme(value);
        } else if (value is AppearancePalette) {
          widget.onPalette?.call(value);
        }
      },
      itemBuilder: (_) => [
        AppMenuItem<Object>(
          value: 'startupSound',
          selected: intro.state.soundEnabled,
          child: AppText(localize(AppString.startupSound)),
        ),
        for (final m in ThemeMode.values)
          AppMenuItem(
            value: m,
            selected: widget.themeMode == m,
            child: AppText(localizeMessage(m.name)),
          ),
        const PopupMenuDivider(),
        for (final palette in AppearancePalette.values)
          AppMenuItem<Object>(
            value: palette,
            enabled: widget.onPalette != null,
            selected: widget.palette == palette,
            child: AppText(
              palette == AppearancePalette.reference
                  ? context.l10n.referencePalette
                  : context.l10n.classicPalette,
            ),
          ),
      ],
      icon: width < HeaderMenuTokens.compactBreakpoint
          ? const Icon(Icons.palette_outlined)
          : null,
      child: width < HeaderMenuTokens.compactBreakpoint
          ? null
          : Padding(
              padding: HeaderMenuTokens.labelPadding,
              child: AppText(context.l10n.view),
            ),
    ),

    if (launched && !compact)
      AppMenuButton<String>(
        tooltip: localize(AppString.scene),
        onSelected: (value) =>
            nativeCommands(editor.state)[switch (value) {
                  'sync' => 'Synchronize scene with narration',
                  'level' => 'Unify narration loudness',
                  _ => 'Scene Settings',
                }]
                ?.call(),
        itemBuilder: (_) => [
          AppMenuItem(
            value: 'settings',
            enabled: nativeCommands(s)['Scene Settings'] != null,
            child: AppText(context.l10n.sceneSettings),
          ),
          AppMenuItem(
            value: 'sync',
            enabled:
                nativeCommands(s)['Synchronize scene with narration'] != null,
            child: AppText(context.l10n.synchronizeSceneNarration),
          ),
          AppMenuItem(
            value: 'level',
            enabled: nativeCommands(s)['Unify narration loudness'] != null,
            child: AppText(context.l10n.unifyNarrationLoudness),
          ),
        ],
        child: Padding(
          padding: HeaderMenuTokens.labelPadding,
          child: AppText(context.l10n.scene),
        ),
      ),
    if (launched)
      AppMenuButton<String>(
        tooltip: localize(AppString.tools),
        icon: compact ? const Icon(Icons.tune_rounded) : null,
        child: compact
            ? null
            : Padding(
                padding: HeaderMenuTokens.labelPadding,
                child: AppText(context.l10n.tools),
              ),
        onSelected: (value) {
          switch (value) {
            case 'en':
            case 'ar':
              guarded(() => context.read<LanguageCubit>().setLanguage(value));
            case 'studio':
              guarded(showScriptStudio);
            case 'director':
              guarded(showVideoDirector);
            case 'snap':
              setState(() => snap = !snap);
            case 'project':
              nativeCommands(editor.state)['Project Settings']?.call();
            case 'scene':
              nativeCommands(editor.state)['Scene Settings']?.call();
            case 'sync':
              nativeCommands(
                editor.state,
              )['Synchronize scene with narration']?.call();
            case 'level':
              nativeCommands(editor.state)['Unify narration loudness']?.call();
            case 'about':
              guarded(() => AppInfoFeature.open(context));
            case 'history':
              guarded(
                () => AppInfoFeature.open(
                  context,
                  destination: AppInfoDestination.history,
                ),
              );
          }
        },
        itemBuilder: (_) => [
          AppMenuItem(
            value: 'en',
            selected: context.read<LanguageCubit>().state.code == 'en',
            child: const AppText('English'),
          ),
          AppMenuItem(
            value: 'ar',
            selected: context.read<LanguageCubit>().state.code == 'ar',
            child: const AppText('العربية'),
          ),
          const PopupMenuDivider(),
          if (!kIsWeb)
            AppMenuItem(
              value: 'studio',
              child: AppText(context.l10n.visualReferenceStudio),
            ),
          if (!kIsWeb)
            AppMenuItem(
              value: 'director',
              enabled:
                  nativeCommands(s)['Save Project'] != null &&
                  cameraDraft == null,
              child: AppText(context.l10n.videoDirector),
            ),
          AppMenuItem(
            value: 'snap',
            selected: snap,
            child: AppText(
              snap ? context.l10n.disableSnapping : context.l10n.enableSnapping,
            ),
          ),
          AppMenuItem(
            value: 'project',
            enabled: nativeCommands(s)['Project Settings'] != null,
            child: AppText(context.l10n.projectSettings),
          ),
          AppMenuItem(
            value: 'scene',
            enabled: nativeCommands(s)['Scene Settings'] != null,
            child: AppText(context.l10n.sceneSettings),
          ),
          if (compact) ...[
            AppMenuItem(
              value: 'sync',
              enabled:
                  nativeCommands(s)['Synchronize scene with narration'] != null,
              child: AppText(context.l10n.synchronizeSceneNarration),
            ),
            AppMenuItem(
              value: 'level',
              enabled: nativeCommands(s)['Unify narration loudness'] != null,
              child: AppText(context.l10n.unifyNarrationLoudness),
            ),
            const PopupMenuDivider(),
            AppMenuItem(
              value: 'about',
              child: AppText(context.l10n.aboutMbsketch),
            ),
            AppMenuItem(
              value: 'history',
              child: AppText(context.l10n.whatSNew),
            ),
          ],
        ],
      ),
    if (!launched || !compact)
      AppMenuButton<bool>(
        tooltip: localize(AppString.help),
        icon: !launched || compact ? const Icon(Icons.help_outline) : null,
        child: !launched || compact
            ? null
            : Padding(
                padding: HeaderMenuTokens.labelPadding,
                child: AppText(context.l10n.help),
              ),
        onSelected: (history) => guarded(
          () => AppInfoFeature.open(
            context,
            destination: history
                ? AppInfoDestination.history
                : AppInfoDestination.about,
          ),
        ),
        itemBuilder: (_) => [
          AppMenuItem(value: false, child: AppText(context.l10n.aboutMbsketch)),
          AppMenuItem(value: true, child: AppText(context.l10n.whatSNew)),
        ],
      ),
  ];
  bool homeOperationRunning = false;
  Future<void> homeOperation(Future<void> Function() action) async {
    if (homeOperationRunning || !mounted) return;
    setState(() => homeOperationRunning = true);
    try {
      await guarded(action);
    } finally {
      if (mounted) setState(() => homeOperationRunning = false);
    }
  }

  Widget launch() => HomePage(
    recentProjects: recentProjects,
    onNew: () => homeOperation(newProject),
    onOpen: () => homeOperation(openProject),
    onVideo: nativeVideoWorkspaceSupported
        ? () => homeOperation(openVideoWorkspace)
        : null,
    busy: homeOperationRunning,
    referenceBackground: widget.palette == AppearancePalette.reference,
    resolvePreview: (p) => ProjectStore().openRecent(p),
    previewRevision: (p) =>
        projectPreviewRevision(recentProjects.state.paths[p.id]),
    recovery: recovery,
    onRecover: () {
      projectSave.attach();
      editor.load(recovery!);
      setState(() => launched = true);
    },
    canReveal: canRevealProjectFile,
    onReveal: revealProjectFile,
    onOpenRecent: (p) => homeOperation(() async {
      final project = await store.openRecent(
        p,
        knownContents: projectSave.state.contents,
        shareMediaFrom: editor.state.project,
      );
      if (!mounted) return;
      projectSave.attach(
        path: store.openedPath,
        contents: store.openedContents,
      );
      editor.load(project);
      setState(() => launched = true);
      if (store.importWarnings.isNotEmpty) {
        message(store.importWarnings.join('\n'));
      }
    }),
  );
  Widget editorBody(
    EditorState s, {
    required Widget libraryPanel,
    required Widget timelinePanel,
  }) => DocumentShortcutScope(
    bindings: {
      if (drawingOrder.state.active) ...{
        const SingleActivator(LogicalKeyboardKey.escape): cancelDrawingOrder,
        for (final meta in [true, false])
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            meta: meta,
            control: !meta,
          ): () =>
              editDrawingOrder(drawingOrder.undoChoice),
      } else ...{
        for (final meta in [true, false]) ...{
          SingleActivator(
            LogicalKeyboardKey.keyS,
            meta: meta,
            control: !meta,
          ): () => guarded(() async {
            await save();
          }),
          SingleActivator(
            LogicalKeyboardKey.keyS,
            meta: meta,
            control: !meta,
            shift: true,
          ): () => guarded(() async {
            await save(asCopy: true);
          }),
          SingleActivator(LogicalKeyboardKey.keyZ, meta: meta, control: !meta):
              editor.undo,
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            meta: meta,
            control: !meta,
            shift: true,
          ): editor.redo,
          SingleActivator(LogicalKeyboardKey.keyC, meta: meta, control: !meta):
              editor.copy,
          SingleActivator(LogicalKeyboardKey.keyX, meta: meta, control: !meta):
              editor.cut,
          SingleActivator(LogicalKeyboardKey.keyV, meta: meta, control: !meta):
              editor.paste,
          SingleActivator(LogicalKeyboardKey.keyA, meta: meta, control: !meta):
              selectAllWithoutReveal,
        },
        const SingleActivator(LogicalKeyboardKey.delete):
            editor.deleteSelection,
        const SingleActivator(LogicalKeyboardKey.space): togglePlay,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            editor.moveSelection(const Offset(-1, 0)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            editor.moveSelection(const Offset(1, 0)),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            editor.moveSelection(const Offset(0, -1)),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            editor.moveSelection(const Offset(0, 1)),
      },
    },
    child: Focus(
      autofocus: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 1100;
          return Column(
            children: [
              if (!wide)
                Row(
                  children: [
                    icon(
                      Icons.photo_library,
                      'Library',
                      () => scaffoldKey.currentState?.openDrawer(),
                    ),
                    const Spacer(),
                    icon(
                      Icons.tune,
                      'Actions',
                      () => scaffoldKey.currentState?.openEndDrawer(),
                    ),
                  ],
                ),
              Expanded(
                child: WorkspaceSplit(
                  minTimelineHeight: box.maxWidth < 600
                      ? 400
                      : box.maxWidth < 1100
                      ? 300
                      : 220,
                  canvas: Row(
                    children: [
                      if (cameraDraft != null && !cameraEditingModal)
                        SizedBox(
                          width: box.maxWidth < 900 ? 250 : 320,
                          child: cameraInspector(),
                        )
                      else if (wide && showLibrary)
                        SizedBox(width: 280, child: libraryPanel),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: cameraDraft == null || cameraEditingModal
                              ? board(s)
                              : CameraCanvas(
                                  draft: cameraDraft!,
                                  renderer: renderer,
                                  clock: cameraClock,
                                  previewing: cameraPreviewing,
                                ),
                        ),
                      ),
                      if (wide && showActions)
                        SizedBox(
                          width: 300,
                          child: actions(
                            s,
                            revealVisible: true,
                            headerOwnsCommands:
                                !HeaderMenuTokens.usesCompactEditor(
                                  box.maxWidth,
                                  MediaQuery.textScalerOf(context).scale(1),
                                ),
                          ),
                        ),
                    ],
                  ),
                  timeline: Directionality(
                    textDirection: TextDirection.ltr,
                    child: timelinePanel,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
  void beginDrawingOrder(DrawingOrderScope scope) {
    if (preview || exporting || editor.state.busy) return;
    drawing.cancel();
    drawingOrder.begin(scope);
  }

  void editDrawingOrder(VoidCallback change) {
    previewStart.invalidate();
    if (preview) stop();
    change();
  }

  void cancelDrawingOrder() {
    previewStart.invalidate();
    if (preview) stop();
    drawingOrder.cancel();
  }

  void applyDrawingOrder() {
    previewStart.invalidate();
    if (!drawingOrder.validate()) return;
    if (preview) stop();
    final draft = drawingOrder.state;
    final result = editor.applyDrawingOrder(
      sceneId: draft.sceneId!,
      documentEpoch: draft.documentEpoch!,
      sourceOrder: draft.sourceIds,
      resultOrder: draft.resultIds,
    );
    if (result == DrawingOrderCommitResult.applied ||
        result == DrawingOrderCommitResult.unchanged) {
      drawingOrder.cancel();
    }
  }

  Future<void> previewDrawingOrder() async {
    if (preview) {
      stop();
      return;
    }
    if (!drawingOrder.validate()) return;
    drawingOrder.setPreviewing(true);
    final request = drawingOrder.state;
    final sourceProject = editor.state.project;
    try {
      final plan = await buildDrawingOrderPreview(editor, drawingOrder);
      if (!mounted || plan == null || !identical(request, drawingOrder.state)) {
        return;
      }
      await startPreview(
        sceneOnly: true,
        temporaryPlan: plan,
        temporaryIsCurrent: () =>
            mounted &&
            !drawingOrder.isClosed &&
            identical(request, drawingOrder.state) &&
            drawingOrder.validate() &&
            identical(sourceProject, editor.state.project),
      );
    } finally {
      if (!drawingOrder.isClosed && identical(request, drawingOrder.state)) {
        drawingOrder.setPreviewing(false);
      }
    }
  }

  Widget orderControls(EditorState s) =>
      BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
        bloc: drawingOrder,
        builder: (context, draft) => DrawingOrderControls(
          active: draft.active,
          canStartSelection: s.selection.isNotEmpty,
          canUndo: draft.canUndo,
          remainingCount: draft.remainingCount,
          selectionOnly: draft.scope == DrawingOrderScope.selection,
          previewBusy: draft.previewing || s.busy || exporting,
          previewing: preview,
          errorKey: draft.errorKey,
          onStartScene: () => beginDrawingOrder(DrawingOrderScope.scene),
          onStartSelection: () =>
              beginDrawingOrder(DrawingOrderScope.selection),
          onUndo: () => editDrawingOrder(drawingOrder.undoChoice),
          onReset: () => editDrawingOrder(drawingOrder.reset),
          onPreview: () => guarded(previewDrawingOrder),
          onCancel: cancelDrawingOrder,
          onApply: applyDrawingOrder,
        ),
      );

  List<DrawingOrderBadge> orderBadges(
    EditorState s,
    double fit,
    Size display,
    DrawingOrderState draft,
  ) {
    final ids = draft.resultIds;
    final positions = {for (var i = 0; i < ids.length; i++) ids[i]: i + 1};
    final eligible = draft.spec!.eligibleIds;
    final chosen = {
      for (final id in draft.choices) ...draft.spec!.unitFor(id)!,
    };
    return [
      for (final g in s.scene.graphics)
        if (g.visible && eligible.contains(g.id))
          DrawingOrderBadge(
            graphicId: g.id,
            name: g.name,
            order: positions[g.id]!,
            anchor: graphicBounds(g).topLeft * fit,
            chosen: chosen.contains(g.id),
          ),
    ];
  }

  Widget board(EditorState s) => BlocSelector<DrawingCubit, DrawingState, bool>(
    bloc: drawing,
    selector: (state) => state.enabled,
    builder: (_, enabled) => Column(
      children: [
        if (drawingOrder.state.active)
          Padding(padding: const EdgeInsets.all(8), child: orderControls(s)),
        Expanded(
          child: drawingBoard(
            s,
            enabled && !preview && !s.busy && !drawingOrder.state.active,
          ),
        ),
      ],
    ),
  );

  Widget orderSurface(
    EditorState s,
    double fit,
    Size display,
    Widget painting,
  ) {
    if (!drawingOrder.state.active || preview) return painting;
    return SizedBox(
      width: display.width,
      height: display.height,
      child: Stack(
        children: [
          painting,
          Positioned.fill(
            child: BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
              bloc: drawingOrder,
              builder: (_, draft) => DrawingOrderOverlay(
                badges: draft.active
                    ? orderBadges(s, fit, display, draft)
                    : const [],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget drawingBoard(EditorState s, bool drawingEnabled) {
    final plan = preview ? previewPlan : s.plan;
    return ColoredBox(
      color: MBSketchThemes.boardSurround(Theme.of(context), widget.palette),
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                if (plan == null) {
                  return const Center(child: AppProgressIndicator());
                }
                final size = plan.project.settings.size;
                final fit = math
                    .min(
                      (box.maxWidth - 40) / size.width,
                      (box.maxHeight - 70) / size.height,
                    )
                    .clamp(.01, 2.0);
                final display = size * fit;
                boardFit = fit;
                boardDisplay = display;
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: preview || drawingEnabled
                      ? null
                      : () {
                          if (drawingOrder.state.active) return;
                          drawing.cancelMoveOnly();
                          selectOnBoard(null);
                        },
                  child: Center(
                    child: InteractiveViewer(
                      transformationController: transform,
                      minScale: .2,
                      maxScale: 8,
                      boundaryMargin: const EdgeInsets.all(600),
                      panEnabled:
                          !drawingEnabled &&
                          (s.selection.isEmpty ||
                              preview ||
                              drawingOrder.state.active),
                      scaleEnabled: !drawingEnabled,
                      child: DrawingSurface(
                        cubit: drawing,
                        sceneId: s.scene.id,
                        boardSize: size,
                        fit: fit,
                        enabled: drawingEnabled,
                        onStroke: (stroke) => editor.add(
                          DrawingGeometry.graphic(
                            stroke,
                            name: context.localizeMessage(
                              drawingToolLabel(stroke.tool),
                            ),
                          ),
                        ),
                        child: GestureDetector(
                          dragStartBehavior: DragStartBehavior.down,
                          onTapUp: preview
                              ? null
                              : (d) {
                                  final point = d.localPosition / fit;
                                  if (drawingOrder.state.active) {
                                    drawingOrder.chooseAt(point);
                                    return;
                                  }
                                  Graphic? hit;
                                  for (final g in s.scene.graphics.reversed) {
                                    if (g.visible &&
                                        graphicContains(g, point)) {
                                      hit = g;
                                      break;
                                    }
                                  }
                                  selectOnBoard(
                                    hit?.id,
                                    additive:
                                        HardwareKeyboard
                                            .instance
                                            .isShiftPressed ||
                                        HardwareKeyboard
                                            .instance
                                            .isControlPressed ||
                                        HardwareKeyboard.instance.isMetaPressed,
                                  );
                                },
                          onDoubleTap: preview || drawingOrder.state.active
                              ? null
                              : () {
                                  final selected = s.scene.graphics
                                      .where((g) => s.selection.contains(g.id))
                                      .firstOrNull;
                                  if (selected?.text != null) {
                                    guarded(() => textEditor(selected));
                                  } else if (selected != null &&
                                      ImageElement.of(selected) != null &&
                                      !selected.locked) {
                                    guarded(() => imageSettings(selected));
                                  }
                                },
                          onPanStart: preview || drawingOrder.state.active
                              ? null
                              : (d) {
                                  layerReveal.gesture(true);
                                  boardGestureViewport = Size(
                                    box.maxWidth,
                                    box.maxHeight,
                                  );
                                  boardGestureInterrupted = false;
                                  selectionDrag.reset();
                                  final point = d.localPosition / fit;
                                  final selected = s.scene.graphics
                                      .where(
                                        (g) =>
                                            s.selection.contains(g.id) &&
                                            g.visible &&
                                            !g.locked,
                                      )
                                      .toList();
                                  final handleScale =
                                      fit * transform.value.getMaxScaleOnAxis();
                                  final handleDistance = 24 / handleScale;
                                  final moveOnly = drawing.state.moveOnly;
                                  final rotationHit =
                                      !moveOnly &&
                                      selected.length == 1 &&
                                      (point -
                                                  graphicRotationHandle(
                                                    selected.single,
                                                    handleDistance,
                                                  ))
                                              .distance <
                                          10 / handleScale;
                                  if (rotationHit) {
                                    final graphic = selected.single;
                                    dragging = true;
                                    rotating = true;
                                    resize = false;
                                    rotationCenter = graphic.rect.center;
                                    rotationPointerAngle = math.atan2(
                                      point.dy - rotationCenter!.dy,
                                      point.dx - rotationCenter!.dx,
                                    );
                                    editor.beginGesture();
                                    return;
                                  }
                                  activeResizeHandle = selected.length == 1
                                      ? hitResizeHandle(
                                          selected.single,
                                          point,
                                          7 / handleScale,
                                          moveOnly: moveOnly,
                                        )
                                      : null;
                                  if (activeResizeHandle != null) {
                                    dragging = true;
                                    resize = true;
                                    editor.beginGesture();
                                    return;
                                  }
                                  Graphic? hit;
                                  if (moveOnly) {
                                    for (final g in selected.reversed) {
                                      if (graphicContains(
                                        g,
                                        point,
                                        inflate: 10 / handleScale,
                                      )) {
                                        hit = g;
                                        break;
                                      }
                                    }
                                  }
                                  for (final g in s.scene.graphics.reversed) {
                                    if (hit != null) break;
                                    if (g.visible &&
                                        !g.locked &&
                                        graphicContains(
                                          g,
                                          point,
                                          inflate: 10 / fit,
                                        )) {
                                      hit = g;
                                      break;
                                    }
                                  }
                                  dragging = hit != null;
                                  if (hit == null) {
                                    selectOnBoard(null);
                                    return;
                                  }
                                  if (!s.selection.contains(hit.id)) {
                                    selectOnBoard(hit.id);
                                  } else {
                                    layerReveal.select(
                                      s.scene.id,
                                      hit.id,
                                      LayerSelectionSource.canvas,
                                    );
                                  }
                                  // Single elements resize only from explicit selected handles.
                                  // Keep the established grouped corner gesture available.
                                  resize =
                                      !moveOnly &&
                                      selected.length > 1 &&
                                      s.selection.contains(hit.id) &&
                                      (point -
                                                  rotatePoint(
                                                    hit.rect.bottomRight,
                                                    hit.rect.center,
                                                    hit.rotation,
                                                  ))
                                              .distance <
                                          14 / fit;
                                  editor.beginGesture();
                                },
                          onPanUpdate: preview || drawingOrder.state.active
                              ? null
                              : (d) {
                                  if (boardGestureInterrupted) return;
                                  if (boardGestureViewport !=
                                      Size(box.maxWidth, box.maxHeight)) {
                                    boardGestureInterrupted = true;
                                    endBoardGesture();
                                    return;
                                  }
                                  if (!dragging) {
                                    transform.value = transform.value.clone()
                                      ..translateByDouble(
                                        d.delta.dx * fit,
                                        d.delta.dy * fit,
                                        0,
                                        1,
                                      );
                                    return;
                                  }
                                  if (rotating && rotationCenter != null) {
                                    final point = d.localPosition / fit;
                                    final angle = math.atan2(
                                      point.dy - rotationCenter!.dy,
                                      point.dx - rotationCenter!.dx,
                                    );
                                    var delta = angle - rotationPointerAngle!;
                                    if (HardwareKeyboard
                                        .instance
                                        .isShiftPressed) {
                                      final current = editor
                                          .state
                                          .scene
                                          .graphics
                                          .firstWhere(
                                            (g) => editor.state.selection
                                                .contains(g.id),
                                          );
                                      const step = math.pi / 12;
                                      final snapped =
                                          ((current.rotation + delta) / step)
                                              .round() *
                                          step;
                                      delta = snapped - current.rotation;
                                    }
                                    editor.rotateSelection(delta);
                                    rotationPointerAngle = angle;
                                  } else if (resize) {
                                    final selected = editor.state.scene.graphics
                                        .where(
                                          (g) => editor.state.selection
                                              .contains(g.id),
                                        )
                                        .toList();
                                    final delta = selected.length == 1
                                        ? rotateVector(
                                            d.delta / fit,
                                            -selected.single.rotation,
                                          )
                                        : d.delta / fit;
                                    if (activeResizeHandle != null) {
                                      editor.resizeSelectionFromHandle(
                                        activeResizeHandle!,
                                        delta,
                                        preserveAspect: HardwareKeyboard
                                            .instance
                                            .isShiftPressed,
                                      );
                                    } else {
                                      editor.resizeSelection(delta);
                                    }
                                  } else {
                                    final current = editor.state;
                                    final result = selectionDrag.update(
                                      current.scene,
                                      current.selection,
                                      current.project.settings.size,
                                      d.delta / fit,
                                      fit * transform.value.getMaxScaleOnAxis(),
                                      snapping:
                                          snap &&
                                          !HardwareKeyboard
                                              .instance
                                              .isAltPressed,
                                    );
                                    setState(() {
                                      guideX = result.x;
                                      guideY = result.y;
                                    });
                                    editor.moveSelection(
                                      result.delta,
                                      history: false,
                                    );
                                  }
                                },
                          onPanEnd: preview || drawingOrder.state.active
                              ? null
                              : (_) => endBoardGesture(),
                          onPanCancel: preview || drawingOrder.state.active
                              ? null
                              : endBoardGesture,
                          onSecondaryTapUp: preview || drawingOrder.state.active
                              ? null
                              : (d) => showContext(d.globalPosition),
                          child: orderSurface(
                            s,
                            fit,
                            display,
                            RepaintBoundary(
                              child: CustomPaint(
                                size: display,
                                painter: ScenePainter(
                                  renderer: renderer,
                                  plan: plan,
                                  time: time,
                                  clock: preview ? previewTime : null,
                                  editorScene: preview ? null : s.sceneIndex,
                                  editorSceneId: preview ? null : s.scene.id,
                                  selection: s.selection,
                                  guideX: guideX,
                                  guideY: guideY,
                                  handleDistance:
                                      24 /
                                      (fit *
                                          transform.value.getMaxScaleOnAxis()),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (!preview && !s.busy && !drawingOrder.state.active)
            Positioned(
              bottom: 8,
              left: 8,
              right: 8,
              child: Align(
                alignment: Alignment.topCenter,
                child: DrawingToolbar(
                  cubit: drawing,
                  onColorChanged: editor.recolorDrawingSelection,
                  onFocusElement:
                      s.scene.graphics.any(
                        (g) => s.selection.contains(g.id) && g.visible,
                      )
                      ? () => guarded(focusSelectedElement)
                      : null,
                  onPreviewSelection: s.selection.isNotEmpty && s.plan != null
                      ? () => guarded(previewSelectedSegment)
                      : null,
                  onDeleteSelection:
                      s.scene.graphics.any(
                        (g) =>
                            s.selection.contains(g.id) &&
                            g.visible &&
                            !g.locked,
                      )
                      ? editor.deleteSelection
                      : null,
                  onEditShape:
                      s.selection.length == 1 &&
                          s.scene.graphics.any(
                            (g) =>
                                s.selection.contains(g.id) &&
                                !g.locked &&
                                g.visible &&
                                DrawingGeometry.canEditStyle(g),
                          )
                      ? () => guarded(editSelectedShape)
                      : null,
                ),
              ),
            ),
          Align(
            alignment: Alignment.topCenter,
            child: Material(
              elevation: 2,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!preview && !drawingOrder.state.active)
                    AppMenuButton<DrawingOrderScope>(
                      tooltip: localize(AppString.drawingOrder),
                      icon: const Icon(Icons.format_list_numbered),
                      onSelected: beginDrawingOrder,
                      itemBuilder: (_) => [
                        AppMenuItem(
                          value: DrawingOrderScope.scene,
                          enabled:
                              !s.busy &&
                              !exporting &&
                              s.scene.graphics.any((g) => g.visible),
                          child: AppText(context.l10n.orderWholeScene),
                        ),
                        AppMenuItem(
                          value: DrawingOrderScope.selection,
                          enabled:
                              !s.busy &&
                              !exporting &&
                              s.scene.graphics.any(
                                (g) => g.visible && s.selection.contains(g.id),
                              ),
                          child: AppText(context.l10n.orderSelection),
                        ),
                      ],
                    ),
                  if (!preview && !drawingOrder.state.active)
                    icon(
                      completingArtwork
                          ? Icons.hourglass_top
                          : Icons.auto_fix_high,
                      'Complete selected artwork with AI',
                      s.busy ||
                              exporting ||
                              completingArtwork ||
                              s.selection.isEmpty
                          ? null
                          : () => editAction('completeArtwork'),
                    ),
                  icon(Icons.zoom_out, 'Zoom Out', () => zoom(.8)),
                  icon(Icons.zoom_in, 'Zoom In', () => zoom(1.25)),
                  icon(
                    Icons.fit_screen,
                    'Zoom to Fit',
                    () => transform.value = Matrix4.identity(),
                  ),
                  icon(
                    Icons.center_focus_strong,
                    'Zoom to Selection',
                    () => zoomToSelection(s),
                  ),
                  BlocBuilder<SnapshotCubit, bool>(
                    bloc: snapshots,
                    builder: (context, saving) => icon(
                      saving
                          ? Icons.hourglass_top
                          : Icons.photo_camera_outlined,
                      saving
                          ? 'Saving snapshot...'
                          : 'Save board snapshot (PNG, 4K+)',
                      saving || s.busy || exporting || plan == null
                          ? null
                          : () => guarded(() async {
                              final request = SceneSnapshot(
                                plan: plan,
                                time: time,
                                sceneId: preview ? null : s.scene.id,
                              );
                              final result = await snapshots.capture(request);
                              if (mounted && result == SnapshotResult.saved) {
                                message(
                                  localize(AppString.snapshotSaved),
                                  kind: FeedbackKind.success,
                                );
                              }
                            }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (s.busy)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AppLinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }

  Future<void> editSelectedShape() async {
    final selected = editor.state.scene.graphics
        .where(
          (g) =>
              editor.state.selection.contains(g.id) && !g.locked && g.visible,
        )
        .toList();
    if (selected.length != 1) return;
    final graphic = selected.single;
    final sceneId = editor.state.scene.id;
    final edited = await showDrawingElementEditor(context, graphic);
    if (!mounted || edited == null || editor.state.scene.id != sceneId) return;
    final current = editor.state.scene.graphics
        .where((g) => g.id == graphic.id)
        .firstOrNull;
    if (!identical(current, graphic)) return;
    if (!identical(edited, graphic)) editor.updateGraphic(edited);
  }

  void selectAllWithoutReveal() {
    layerReveal.clear();
    editor.selectAll();
  }

  void selectOnBoard(String? id, {bool additive = false}) {
    editor.select(id, additive: additive);
    if (id == null || !editor.state.selection.contains(id)) {
      layerReveal.clear();
    } else {
      layerReveal.select(
        editor.state.scene.id,
        id,
        LayerSelectionSource.canvas,
      );
    }
  }

  void showSelectedInLayers() {
    final state = editor.state;
    final active = layerReveal.target;
    final id =
        active?.sceneId == state.scene.id &&
            state.selection.contains(active?.graphicId)
        ? active!.graphicId
        : state.scene.graphics
              .where((g) => state.selection.contains(g.id))
              .firstOrNull
              ?.id;
    if (id == null) return;
    layerReveal.select(state.scene.id, id, LayerSelectionSource.explicit);
    if (MediaQuery.sizeOf(context).width >= 1100) {
      setState(() => showActions = true);
    } else {
      scaffoldKey.currentState?.openEndDrawer();
    }
  }

  void endBoardGesture() {
    selectionDrag.reset();
    activeResizeHandle = null;
    editor.endGesture();
    layerReveal.gesture(false);
    resize = false;
    rotating = false;
    dragging = false;
    rotationCenter = null;
    rotationPointerAngle = null;
    setState(() {
      guideX = null;
      guideY = null;
    });
  }

  void zoom(double factor) {
    transform.value = transform.value.clone()
      ..scaleByDouble(factor, factor, 1, 1);
  }

  void zoomToSelection(EditorState s) {
    final selected = s.scene.graphics
        .where((g) => s.selection.contains(g.id))
        .toList();
    if (selected.isEmpty) return;
    final bounds = selected
        .map((g) => g.rect)
        .reduce((a, b) => a.expandToInclude(b));
    final scale =
        (math.min(
                  boardDisplay.width / (bounds.width * boardFit),
                  boardDisplay.height / (bounds.height * boardFit),
                ) *
                .8)
            .clamp(.2, 8.0);
    transform.value = Matrix4.identity()
      ..translateByDouble(
        boardDisplay.width / 2 - bounds.center.dx * boardFit * scale,
        boardDisplay.height / 2 - bounds.center.dy * boardFit * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  bool completingArtwork = false;
  late final selectedGraphicExport = SelectedGraphicExportOperation(
    editor,
    art,
    save: (file) => pickerMemory.saveFile(
      fileName: file.name,
      bytes: file.bytes,
      mimeType: file.mimeType,
    ),
  );
  bool get savingSelectionImage => selectedGraphicExport.isRunning;
  Future<void> completeSelectedArtwork({bool separate = false}) async {
    if (completingArtwork ||
        preview ||
        exporting ||
        editor.state.busy ||
        drawingOrder.state.active) {
      return;
    }
    setState(() => completingArtwork = true);
    try {
      if (separate) {
        await openArtworkSeparation(context, editor);
      } else {
        await openArtworkCompletion(context, editor);
      }
    } catch (_) {
      if (mounted) {
        message(
          'Could not open artwork completion. Try again.',
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => completingArtwork = false);
    }
  }

  Future<void> saveSelectionImage() async {
    if (preview || exporting) return;
    final result = await selectedGraphicExport.run(isOpen: () => mounted);
    if (!mounted) return;
    switch (result) {
      case SelectedGraphicExportResult.noSelection:
        message('Select an image first');
      case SelectedGraphicExportResult.saved:
        message('Image saved', kind: FeedbackKind.success);
      case SelectedGraphicExportResult.failed:
        message('Could not save image', kind: FeedbackKind.error);
      case SelectedGraphicExportResult.inProgress:
      case SelectedGraphicExportResult.cancelled:
      case SelectedGraphicExportResult.discarded:
        break;
    }
  }

  void editAction(String action) {
    if (preview || exporting) return;
    if (cameraDraft != null) {
      if (action == 'delete' &&
          (cameraDraft!.originalId != null ||
              cameraDraft!.originalFocusId != null)) {
        finishCameraDraft(remove: true);
      }
      return;
    }
    switch (action) {
      case 'undo':
        editor.undo();
      case 'redo':
        editor.redo();
      case 'copy':
        editor.copy();
      case 'cut':
        editor.cut();
      case 'paste':
        editor.paste();
      case 'duplicate':
        editor.duplicate();
      case 'delete':
        editor.deleteSelection();
      case 'showLayers':
        showSelectedInLayers();
      case 'focus':
        unawaited(guarded(focusSelectedElement));
      case 'previewSegment':
        unawaited(guarded(previewSelectedSegment));
      case 'saveImage':
        unawaited(saveSelectionImage());
      case 'separateArtwork':
        unawaited(guarded(() => completeSelectedArtwork(separate: true)));
      case 'completeArtwork':
        unawaited(guarded(completeSelectedArtwork));
      case 'group':
        editor.group();
      case 'ungroup':
        editor.ungroup();
    }
  }

  Future<void> showContext(Offset point) async {
    final result = await showMenu<String>(
      context: context,
      position: contextMenuPosition(context, point),
      shape: menuShape(context),
      constraints: const BoxConstraints(minWidth: 224, maxWidth: 320),
      items: [
        for (final e in [
          ('copy', 'Copy'),
          ('cut', 'Cut'),
          ('paste', 'Paste'),
          ('duplicate', 'Duplicate'),
          ('saveImage', 'Save image to device'),
          ('showLayers', 'Show in layers'),
          ('completeArtwork', 'Complete selected artwork with AI'),
          ('separateArtwork', 'Separate elements for independent timing'),
          ('focus', 'Focus on selection'),
          ('previewSegment', 'Preview selected segment'),
          ('group', 'Group'),
          ('ungroup', 'Ungroup'),
          ('delete', 'Delete'),
        ])
          AppMenuItem(
            value: e.$1,
            enabled: (e.$1 == 'completeArtwork' || e.$1 == 'separateArtwork')
                ? !editor.state.busy &&
                      !completingArtwork &&
                      editor.state.selection.isNotEmpty
                : e.$1 == 'showLayers'
                ? editor.state.selection.isNotEmpty
                : e.$1 == 'focus'
                ? !editor.state.busy &&
                      editor.state.scene.graphics.any(
                        (g) =>
                            editor.state.selection.contains(g.id) && g.visible,
                      )
                : e.$1 == 'previewSegment'
                ? !editor.state.busy && editor.state.selection.isNotEmpty
                : e.$1 != 'saveImage' ||
                      (!savingSelectionImage &&
                          !preview &&
                          !exporting &&
                          editor.state.selection.isNotEmpty &&
                          editor.state.scene.graphics
                              .where(
                                (g) => editor.state.selection.contains(g.id),
                              )
                              .every(canSaveGraphicFile)),
            child: AppText(localizeMessage(e.$2)),
          ),
      ],
    );
    if (result != null) editAction(result);
  }

  Widget library() => Material(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: AppText(
                  context.l10n.libraryLabel,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              AppIconButton(
                tooltip: localize(AppString.manageLibrary),
                icon: const Icon(Icons.folder_open_outlined),
                onPressed: () async {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => LibraryManager(
                      library: libraryCubit,
                      onImport: importLibrarySvgs,
                      validator: LibraryGraphicValidator(art),
                    ),
                  );
                  if (mounted) {
                    await libraryCubit.searchGraphics(
                      libraryTab == 1 ? filter : '',
                    );
                  }
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: AppTextField(
            onChanged: (v) {
              final value = v.toLowerCase();
              setState(() => filter = value);
              if (libraryTab == 1) {
                unawaited(libraryCubit.searchGraphics(value));
              }
            },
            decoration: InputDecoration(
              hintText: localize(AppString.searchLibrary),
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final (i, item) in [
              (Icons.category, 'Shapes'),
              (Icons.photo_library_outlined, 'Graphics'),
              (Icons.text_fields, 'Text'),
              (Icons.dashboard_outlined, 'Templates'),
            ].indexed)
              AppIconButton(
                tooltip: localizeMessage(item.$2),
                color: libraryTab == i
                    ? Theme.of(context).colorScheme.primary
                    : null,
                onPressed: () {
                  setState(() => libraryTab = i);
                  if (i == 1) {
                    unawaited(libraryCubit.searchGraphics(filter));
                  }
                },
                icon: Icon(item.$1),
              ),
          ],
        ),
        Expanded(
          child: libraryTab == 2
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AppText(context.l10n.text, style: TextStyle(fontSize: 20)),
                    const SizedBox(height: 12),
                    AppText(
                      context
                          .l10n
                          .chooseFontAdjustStylePreviewActualDrawingBeforeAddingIt,
                    ),
                    const SizedBox(height: 16),
                    AppButton.elevatedIcon(
                      onPressed: () => guarded(() => textEditor()),
                      icon: const Icon(Icons.text_fields),
                      label: AppText(context.l10n.addText),
                    ),
                  ],
                )
              : libraryTab == 3
              ? LibraryTemplatesList(
                  filter: filter,
                  templates: templates,
                  onAddBuiltIn: (name) => guarded(() => addTemplate(name)),
                  onAddSaved: (template) => editor.addScene(template: template),
                  onRenameSaved: (template, name) => guarded(
                    () => libraryCubit.renameTemplate(template.id, name),
                  ),
                  onDeleteSaved: (template) =>
                      guarded(() => libraryCubit.removeTemplate(template.id)),
                )
              : LibraryCatalogGrid(
                  catalog: catalog,
                  graphics: userLibrary,
                  tab: libraryTab,
                  filter: filter,
                  hasMore: libraryCubit.state.hasMoreGraphics,
                  onAddBuiltIn: (item) => guarded(() => addAsset(item)),
                  onAddSaved: (graphic) =>
                      editor.add(graphic.copyWith(id: newId())),
                  onRenameSaved: (graphic, name) => guarded(
                    () => libraryCubit.renameGraphic(graphic.id, name),
                  ),
                  onDeleteSaved: (graphic) =>
                      guarded(() => libraryCubit.removeGraphic(graphic.id)),
                  onLoadMore: libraryCubit.loadMoreGraphics,
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton.secondaryIcon(
                onPressed: () => guarded(importImage),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: AppText(context.l10n.importPngJpeg),
              ),
              AppButton.secondaryIcon(
                onPressed: () => guarded(importSvg),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: AppText(context.l10n.importSvg),
              ),
              const SvgGuideButton(),
            ],
          ),
        ),
      ],
    ),
  );
  Future<void> showVideoDirector() async {
    if (playing) stop();
    await openVideoDirector(
      context,
      editor: editor,
      picker: pickerMemory,
      save: save,
      export: export,
    );
  }

  Future<void> showScriptStudio() async {
    if (playing) stop();
    final project = editor.state.project;
    final scenes = await openScriptStudio(
      context,
      project,
      art,
      startWithReference: true,
    );
    ScriptSceneResultOperation(editor)
        .apply(scenes, projectId: project.id, isOpen: mounted);
  }

  Future<void> addTemplate(String name) async {
    await TemplateAdditionOperation(editor).run(name);
  }

  Widget actions(
    EditorState s, {
    bool revealVisible = false,
    bool headerOwnsCommands = false,
  }) => LayoutBuilder(
    builder: (context, box) => Material(
      child: Column(
        children: [
          if (!headerOwnsCommands) ...[
            Padding(
              padding: EdgeInsets.all(12),
              child: AppText(
                context.l10n.action,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            EditorToolsActions(
              expanded: box.maxHeight >= EditorToolsActions.expandedHeight,
              onSave: () => guarded(() async {
                await save(asCopy: true);
              }),
              onPreview: s.busy || cameraDraft != null
                  ? null
                  : () => guarded(() => startPreview()),
              onExport: s.busy || exporting || cameraDraft != null
                  ? null
                  : () => guarded(export),
              onSceneSettings: () => guarded(sceneSettings),
              onProjectSettings: () => guarded(projectSettings),
            ),
          ],
          Expanded(
            child: LayersWorkspace(
              panel: layerPanel,
              state: s,
              visible: revealVisible,
              onOrderChoice: drawingOrder.state.active
                  ? drawingOrder.choose
                  : null,
              onImage: (g) => guarded(() => imageSettings(g)),
              onText: (g) => guarded(() => textEditor(g)),
              onReveal: (ids) => zoomToSelection(s.copyWith(selection: ids)),
              onPreview: (ids) => guarded(() async {
                final plan = editor.state.plan;
                if (plan == null) return;
                await startPreview(
                  range: PreviewRange.selected(
                    plan,
                    editor.state.sceneIndex,
                    ids,
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    ),
  );
  void reorderSelected(bool top) => editor.moveLayers(
    editor.state.selection,
    top ? LayerPlacement.last : LayerPlacement.first,
  );

  Widget timeline(EditorState s) {
    final scope = playbackScope.state;
    final range = scope.range;
    final plan = s.plan;
    final duration = plan?.duration ?? 0;
    final fit = switch (scope.mode) {
      PlaybackScope.project => TimelineFit.project,
      PlaybackScope.scene => TimelineFit.scene,
      PlaybackScope.selection => TimelineFit.selection,
    };
    final action = switch (scope.mode) {
      PlaybackScope.project => 'Play project',
      PlaybackScope.scene => 'Play scene',
      PlaybackScope.selection => 'Preview selection',
    };
    return TimelinePanel(
      onAdd: editor.addScene,
      projectId: s.project.id,
      plan: plan,
      sceneId: scope.sceneId ?? s.scene.id,
      playbackFit: fit,
      fitRequest: scope.fitRequest,
      scopeRange: range == null ? null : (range.start, range.end),
      selectionRange: scope.mode == PlaybackScope.selection && range != null
          ? (range.start, range.end)
          : null,
      onScopeChanged: (mode) => choosePlaybackScope(switch (mode) {
        TimelineFit.scene => PlaybackScope.scene,
        TimelineFit.selection => PlaybackScope.selection,
        _ => PlaybackScope.project,
      }),
      currentTime: () => time,
      playbackControls: ValueListenableBuilder<double>(
        valueListenable: previewTime,
        builder: (context, currentTime, _) => LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 400;
            final label = playing ? 'Pause' : action;
            return Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Tooltip(
                  message: localizeMessage(label),
                  child: AppButton.primaryIcon(
                    key: const ValueKey('timeline-play'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(180, 44),
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 10 : 18,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    onPressed:
                        s.busy ||
                            exporting ||
                            cameraDraft != null ||
                            !scope.playable
                        ? null
                        : togglePlay,
                    icon: Icon(
                      playing ? Icons.pause : Icons.play_arrow,
                      size: 26,
                    ),
                    label: AppText(localizeMessage(label)),
                  ),
                ),
                if (preview) icon(Icons.stop, 'Stop Preview', stop),
                SizedBox(
                  width: compact ? 170 : 190,
                  child: AppText.title(
                    '${timelineTimeLabel(currentTime)} / ${timelineTimeLabel(duration)}',
                    key: const ValueKey('timeline-current-time'),
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            );
          },
        ),
      ),
      rangeControls: TimelineRangeControls(
        scope: scope,
        onLoopChanged: playbackScope.setLoop,
        onAdjustRange: () => guarded(adjustPreviewRange),
      ),
      tracks: (view) => TimelineStrip(
        waveforms: waveforms,
        project: s.project,
        plan: plan,
        renderer: renderer,
        zoom: 1,
        view: view,
        clock: previewTime,
        previewRange: range,
        selectedVoiceoverClipId: scope.audioClipId,
        selectedVoiceoverSceneId:
            scope.mode == PlaybackScope.selection &&
                scope.target == PlaybackTarget.voiceover
            ? scope.sceneId
            : null,
        selectedCameraId:
            cameraDraft?.originalId ??
            (scope.mode == PlaybackScope.selection &&
                    scope.target == PlaybackTarget.camera
                ? scope.cameraId
                : null),
        selectedMusic:
            scope.mode == PlaybackScope.selection &&
            scope.target == PlaybackTarget.music,
        onSeek: seek,
        selected: s.sceneIndex,
        onSelect: (i) {
          stop(resetTime: false);
          editor.selectScene(i);
        },
        onMenu: sceneContext,
        onPreview: s.busy || exporting
            ? null
            : (i) => guarded(() async {
                stop(resetTime: false);
                editor.selectScene(i);
                await startPreview(sceneOnly: true);
              }),
        onReorder: (from, to) {
          stop(resetTime: false);
          editor.reorderScene(from, to);
        },
        onAdd: editor.addScene,
        onMusic: () => guarded(() async {
          stop(resetTime: false);
          playbackScope.chooseClip(PlaybackTarget.music, s.scene.id);
          await audioSettings(false);
        }),
        onAudio: (i) => guarded(() => editSceneNarration(i)),
        onAudioClip: (i, clipId) =>
            guarded(() => editSceneNarration(i, clipId: clipId)),
        onAddCamera: () => guarded(addCameraMovement),
        onCameraMenu: cameraContext,
        onCamera: (i, c) => guarded(() async {
          stop(resetTime: false);
          editor.selectScene(i);

          final original = editor.state.scene;
          final updated = await editCameraEffect(original, c);
          if (updated != null && identical(original, editor.state.scene)) {
            editor.replaceScene(updated);
          }
        }),
      ),
    );
  }

  Future<void> cameraContext(int index, CameraMove camera, Offset point) async {
    final source = editor.state.project;
    final scene = source.scenes[index];
    final value = await showMenu<String>(
      context: context,
      position: contextMenuPosition(context, point),
      shape: menuShape(context),
      items: [
        AppMenuItem(value: 'edit', child: AppText(localize(AppString.edit))),
        AppMenuItem(
          value: 'duplicate',
          child: AppText(localize(AppString.duplicate)),
        ),
        AppMenuItem(
          value: 'toggle',
          child: AppText(
            (camera.enabled
                ? localize(AppString.disableWithoutRemovingSettings)
                : localize(AppString.enableCameraMovement)),
          ),
        ),
        AppMenuItem(
          value: 'delete',
          child: AppText(localize(AppString.deleteMovement)),
        ),
      ],
    );
    if (!mounted || !identical(source, editor.state.project) || value == null) {
      return;
    }
    await guarded(() async {
      stop(resetTime: false);
      editor.selectScene(index);
      if (value == 'edit') {
        final result = await editCameraEffect(scene, camera);
        if (result != null && identical(source, editor.state.project)) {
          editor.replaceScene(result);
        }
        return;
      }
      final result = switch (value) {
        'delete' => removeCamera(scene, camera),
        'duplicate' => duplicateCamera(scene, source.settings, camera),
        _ => toggleCamera(scene, camera),
      };
      editor.replaceScene(result);
    });
  }

  Future<void> sceneContext(int index, Offset point) async {
    editor.selectScene(index);
    final value = await showMenu<String>(
      context: context,
      position: contextMenuPosition(context, point),
      shape: menuShape(context),
      constraints: const BoxConstraints(minWidth: 224, maxWidth: 320),
      items: [
        for (final (v, l) in [
          ('preview', 'Preview Scene'),
          ('settings', 'Scene Settings'),
          ('duplicate', 'Duplicate Scene'),
          ('template', 'Save as Template'),
          ('delete', 'Delete Scene'),
        ])
          AppMenuItem(value: v, child: AppText(localizeMessage(l))),
      ],
    );
    await guarded(() async {
      switch (value) {
        case 'preview':
          await startPreview(sceneOnly: true);
        case 'settings':
          await sceneSettings();
        case 'duplicate':
          editor.duplicateScene();
        case 'template':
          await libraryCubit.addTemplate(
            portableDesignProfileScene(
              editor.state.project,
              editor.state.scene,
            ),
          );
        case 'delete':
          editor.deleteScene();
      }
    });
  }

  Future<void> projectSettings() =>
      showProjectSettingsDialog(context, editor: editor, picker: pickerMemory);

  Future<void> sceneSettings() => showSceneSettingsDialog(
    context,
    editor: editor,
    openCamera: (scene, {original}) =>
        openCameraDraft(scene, original: original, modal: true),
    openVoiceover: () => guarded(() => audioSettings(true)),
  );

  Future<CameraMove?> cameraDialog([
    CameraMove? original,
    Scene? sceneOverride,
  ]) => showCameraEffectDialog(
    context,
    editor: editor,
    renderer: renderer,
    original: original,
    sceneOverride: sceneOverride,
  );

  Future<void> editSceneNarration(int index, {String? clipId}) async {
    stop(resetTime: false);
    editor.selectScene(index);
    playbackScope.chooseClip(
      PlaybackTarget.voiceover,
      editor.state.scene.id,
      audioClipId: clipId,
    );
    await manageSceneAudio(initialClipId: clipId);
  }

  Future<void> manageSceneAudio({String? initialClipId}) async {
    if (editor.state.plan == null || editor.state.busy) await editor.rebuild();
    if (!mounted || editor.state.plan == null) return;
    await showSceneAudioDialog(
      context,
      editor: editor,
      waveforms: waveforms,
      picker: pickerMemory,
      initialClipId: initialClipId,
      pickWhenEmpty: true,
      sceneDuration:
          editor.state.plan!.segments[editor.state.sceneIndex].plan.duration,
    );
  }

  Future<void> levelNarration() async {
    stop(resetTime: false);
    await showAudioLeveling(context, editor: editor, waveforms: waveforms);
  }

  Future<void> synchronizeScene() async {
    stop(resetTime: false);
    await showSceneSynchronization(
      context,
      editor: editor,
      waveforms: waveforms,
      picker: pickerMemory,
    );
  }

  Future<void> audioSettings(bool voice) async {
    if (voice) {
      await manageSceneAudio();
      return;
    }
    await showBackgroundMusicDialog(
      context,
      editor: editor,
      pickerMemory: pickerMemory,
    );
  }

  Future<String?> textDialog(String title, String initial) =>
      showDialog<String>(
        context: context,
        builder: (ctx) {
          var value = initial;
          return AppDialog.alert(
            title: AppText(localizeMessage(title)),
            content: AppTextField.form(
              initialValue: initial,
              autofocus: true,
              onChanged: (v) => value = v,
              onFieldSubmitted: (v) => Navigator.pop(ctx, v),
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(ctx),
                child: AppText(ctx.l10n.cancel),
              ),
              AppButton.elevated(
                onPressed: () => Navigator.pop(ctx, value),
                child: AppText(ctx.l10n.create),
              ),
            ],
          );
        },
      );
  Widget colorPicker(
    int selected,
    ValueChanged<int> onChanged, {
    bool includeGraphite = false,
  }) => ProjectInkPalette(
    selected: selected,
    onChanged: onChanged,
    includeGraphite: includeGraphite,
  );

  Widget icon(IconData data, String tooltip, VoidCallback? action) =>
      AppIconButton(
        tooltip: localizeMessage(tooltip),
        icon: Icon(data, size: 19),
        onPressed: action,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: const EdgeInsets.all(5),
      );
}

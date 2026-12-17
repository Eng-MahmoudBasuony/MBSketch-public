import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../app/di/automation_dependencies.dart';
import '../../../../app/di/editor_dependencies.dart';
import '../../../../app/di/startup_dependencies.dart';
import '../../../../app/lifecycle/app_exit_review.dart';
import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_file_reader.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/snapping.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import '../../../camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/layout/touch_target_scope.dart';
import '../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../drawing/domain/sessions/drawing_cubit.dart';
import '../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../layers/presentation/layer_panel/layer_panel_cubit.dart';
import '../../../layers/presentation/layer_panel/layer_reveal_intent.dart';
import '../../../library/domain/sessions/library_cubit.dart';
import '../../../project_files/domain/recovery_save_debounce.dart';
import '../../../project_files/presentation/project_save/project_save_cubit.dart';
import '../../../snapshot/presentation/snapshot/snapshot_cubit.dart';
import '../../../startup/presentation/startup/startup_cubit.dart';
import '../../../startup/presentation/startup/startup_intro_cubit.dart';
import '../../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import '../../domain/document/editor_cubit.dart';
import '../../domain/use_cases/preview_start_operation.dart';
import 'controllers/board_gesture_controller.dart';
import 'controllers/camera_preview_clock.dart';
import 'controllers/preview_playback_clock.dart';
import 'editor_app.dart';

/// Shared resources of a single mounted editor. Only the concrete window starts
/// subscriptions and releases these resources. Window actions borrow them.
abstract class EditorSession extends State<EditorWindow>
    with SingleTickerProviderStateMixin {
  final store = createEditorStore();
  final art = ArtworkStore();
  final audio = AudioPlayback();
  late final projectSave = createEditorSave(store);
  StreamSubscription<ProjectSaveState>? saveSubscription;
  final pickerMemory = FilePickerMemory();

  // Startup resources
  final _sound = createStartupSound();
  late final startupAudio = _sound.audio;
  late final startupSoundPreferences = _sound.preferences;
  late final startupArtwork = resolveStartupArtwork(widget.startupArtwork);
  late final StartupIntroCubit intro;
  bool startupArtworkReleaseScheduled = false;

  // Document and rendering
  late final EditorCubit editor = EditorCubit(art);
  late final connection = createEditorConnection(editor);
  late final DrawingCubit drawing = createEditorDrawing();
  late final renderer = DoodleRenderer(art);
  final waveforms = WaveformRepository();
  void tick(Duration elapsed);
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

  // Library and recent projects
  List<Map<String, dynamic>> catalog = [];
  late final LibraryCubit libraryCubit = LibraryCubit(store);
  StreamSubscription<LibraryState>? librarySubscription;
  List<Graphic> get userLibrary => libraryCubit.state.graphics;
  List<Scene> get templates => libraryCubit.state.templates;
  late final recentProjects = createEditorRecents(store);
  DoodleProject? recovery;
  bool launched = false, playing = false, preview = false, exporting = false;
  Future<void> prepareStartup(StartupStage stage);
  late final startup = StartupCubit(prepareStartup);
  bool get ready => intro.state.transitioned;

  // Workspace and selection
  CameraDraftCubit? cameraDraft;
  final cameraPreview = CameraPreviewClock();
  bool showLibrary = true, showActions = true, snap = true;
  bool toolsDrawerOpen = false;
  final layerReveal = LayerRevealIntent();
  late final layerPanel = LayerPanelCubit(editor, layerReveal);
  late final drawingOrder = DrawingOrderCubit(editor);
  StreamSubscription<DrawingOrderState>? drawingOrderSubscription;

  // Preview clock
  final previewTime = ValueNotifier<double>(0);
  double get time => previewTime.value;
  set time(double value) => previewTime.value = value;
  final playbackClock = PreviewPlaybackClock();

  // Window callbacks
  void updateView(VoidCallback change) => setState(change);
  SelectionDrag get selectionDrag;
  Future<void> export();
  Widget library();
  Widget timeline(EditorState s);
  void selectOnBoard(String? id, {bool additive = false});

  // Canvas interaction
  late final boardGestures = BoardGestureController(
    editor: editor,
    layerReveal: layerReveal,
    transform: transform,
    selectionDrag: selectionDrag,
    selectOnBoard: selectOnBoard,
    onGuidesChanged: () => setState(() {}),
  );
  bool get dragging => boardGestures.dragging;
  double boardFit = 1;
  Size boardDisplay = const Size(960, 540);

  // Recovery and app lifecycle
  late final recoverySave = RecoverySaveDebounce(
    save: store.autosave,
    onError: (error) => message(
      localize(AppString.recoverySaveFailed, {'error': error.toString()}),
    ),
  );
  AppLifecycleListener? exitListener;
  late final AppExitReview appExit;
  final nativeCommandScope = NativeCommandScopeCubit();

  // Media and playback
  final videoAudioReader = AudioFileReader(WaveformRepository());
  bool videoWorkspaceOpen = false;
  StreamSubscription<EditorState>? subscription;
  ProjectPlan? previewPlan;
  final playbackScope = PlaybackScopeCubit();
  late final previewStart = PreviewStartOperation(editor, playbackScope, audio);
  StreamSubscription<PlaybackScopeState>? scopeSubscription;

  // Feedback for actions that may finish after disposal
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

  Widget icon(IconData data, String tooltip, VoidCallback? action) =>
      AppIconButton(
        tooltip: localizeMessage(tooltip),
        icon: Icon(data, size: 19),
        onPressed: action,
        visualDensity: TouchTargetScope.applies(context)
            ? VisualDensity.standard
            : null,
        constraints: TouchTargetScope.applies(context)
            ? const BoxConstraints.tightFor(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
              )
            : const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: const EdgeInsets.all(5),
      );
}

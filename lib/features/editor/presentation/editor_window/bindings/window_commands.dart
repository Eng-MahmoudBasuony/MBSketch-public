part of '../editor_window_state.dart';

/// Public command surface used by native menus and editor integrations.
mixin _WindowCommands on EditorSession {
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

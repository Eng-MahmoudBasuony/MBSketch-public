import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/rendering/graphic_file_export.dart';
import '../../../../design_system/presentation/context_menu_position.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../image_elements/domain/use_cases/selected_graphic_export.dart';
import '../../../../reference_studio/presentation/artwork_completion/artwork_completion_route.dart';
import '../../../../reference_studio/presentation/artwork_separation/artwork_separation_route.dart';
import '../editor_session.dart';
import 'camera_actions.dart';
import 'playback_actions.dart';
import 'selection_actions.dart';

final class ArtworkActions {
  ArtworkActions({
    required this._window,
    required this._camera,
    required this._playback,
    required this._selection,
  });

  final EditorSession _window;
  final CameraActions _camera;
  final PlaybackActions _playback;
  final SelectionActions _selection;

  bool completingArtwork = false;
  late final selectedGraphicExport = SelectedGraphicExportOperation(
    _window.editor,
    _window.art,
    save: (file) => _window.pickerMemory.saveFile(
      fileName: file.name,
      bytes: file.bytes,
      mimeType: file.mimeType,
    ),
  );
  bool get savingSelectionImage => selectedGraphicExport.isRunning;
  Future<void> completeSelectedArtwork({bool separate = false}) async {
    if (completingArtwork ||
        _window.preview ||
        _window.exporting ||
        _window.editor.state.busy ||
        _window.drawingOrder.state.active) {
      return;
    }
    _window.updateView(() => completingArtwork = true);
    try {
      if (separate) {
        await openArtworkSeparation(_window.context, _window.editor);
      } else {
        await openArtworkCompletion(_window.context, _window.editor);
      }
    } catch (_) {
      if (_window.mounted) {
        _window.message(
          'Could not open artwork completion. Try again.',
          kind: FeedbackKind.error,
        );
      }
    } finally {
      if (_window.mounted) _window.updateView(() => completingArtwork = false);
    }
  }

  Future<void> saveSelectionImage() async {
    if (_window.preview || _window.exporting) return;
    final result = await selectedGraphicExport.run(
      isOpen: () => _window.mounted,
    );
    if (!_window.mounted) return;
    switch (result) {
      case SelectedGraphicExportResult.noSelection:
        _window.message('Select an image first');
      case SelectedGraphicExportResult.saved:
        _window.message('Image saved', kind: FeedbackKind.success);
      case SelectedGraphicExportResult.failed:
        _window.message('Could not save image', kind: FeedbackKind.error);
      case SelectedGraphicExportResult.inProgress:
      case SelectedGraphicExportResult.cancelled:
      case SelectedGraphicExportResult.discarded:
        break;
    }
  }

  void editAction(String action) {
    if (_window.preview || _window.exporting) return;
    if (_window.cameraDraft != null) {
      if (action == 'delete' &&
          (_window.cameraDraft!.originalId != null ||
              _window.cameraDraft!.originalFocusId != null)) {
        _camera.finishCameraDraft(remove: true);
      }
      return;
    }
    switch (action) {
      case 'undo':
        _window.editor.undo();
      case 'redo':
        _window.editor.redo();
      case 'copy':
        _window.editor.copy();
      case 'cut':
        _window.editor.cut();
      case 'paste':
        _window.editor.paste();
      case 'duplicate':
        _window.editor.duplicate();
      case 'delete':
        _window.editor.deleteSelection();
      case 'showLayers':
        _selection.showSelectedInLayers();
      case 'focus':
        unawaited(_window.guarded(_camera.focusSelectedElement));
      case 'previewSegment':
        unawaited(_window.guarded(_playback.previewSelectedSegment));
      case 'saveImage':
        unawaited(saveSelectionImage());
      case 'separateArtwork':
        unawaited(
          _window.guarded(() => completeSelectedArtwork(separate: true)),
        );
      case 'completeArtwork':
        unawaited(_window.guarded(completeSelectedArtwork));
      case 'group':
        _window.editor.group();
      case 'ungroup':
        _window.editor.ungroup();
    }
  }

  Future<void> showContext(Offset point) async {
    final result = await showMenu<String>(
      context: _window.context,
      position: contextMenuPosition(_window.context, point),
      shape: menuShape(_window.context),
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
                ? !_window.editor.state.busy &&
                      !completingArtwork &&
                      _window.editor.state.selection.isNotEmpty
                : e.$1 == 'showLayers'
                ? _window.editor.state.selection.isNotEmpty
                : e.$1 == 'focus'
                ? !_window.editor.state.busy &&
                      _window.editor.state.scene.graphics.any(
                        (g) =>
                            _window.editor.state.selection.contains(g.id) &&
                            g.visible,
                      )
                : e.$1 == 'previewSegment'
                ? !_window.editor.state.busy &&
                      _window.editor.state.selection.isNotEmpty
                : e.$1 != 'saveImage' ||
                      (!savingSelectionImage &&
                          !_window.preview &&
                          !_window.exporting &&
                          _window.editor.state.selection.isNotEmpty &&
                          _window.editor.state.scene.graphics
                              .where(
                                (g) => _window.editor.state.selection.contains(
                                  g.id,
                                ),
                              )
                              .every(canSaveGraphicFile)),
            child: AppText(_window.localizeMessage(e.$2)),
          ),
      ],
    );
    if (result != null) editAction(result);
  }
}

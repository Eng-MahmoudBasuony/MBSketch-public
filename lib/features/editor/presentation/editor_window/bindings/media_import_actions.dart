import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/platform/file_picker_memory.dart';
import '../../../../../core/platform/pick_bytes.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../image_elements/domain/image_import.dart';
import '../../../../image_elements/domain/use_cases/image_import_operation.dart';
import '../../../../image_elements/domain/use_cases/svg_batch_import.dart';
import '../../../../image_elements/domain/use_cases/svg_import.dart';
import '../../../../image_elements/presentation/image_editor/image_element_dialog.dart';
import '../../../../image_elements/presentation/image_editor/svg_import_notice.dart';
import '../../../../library/domain/use_cases/built_in_artwork_operation.dart';
import '../../../../text_editing/domain/use_cases/text_operation.dart';
import '../../../../text_editing/presentation/text_editor/text_editor_dialog.dart';
import '../editor_session.dart';
import 'playback_actions.dart';

final class MediaImportActions {
  MediaImportActions(this._window, this._playback);

  final EditorSession _window;
  final PlaybackActions _playback;

  Future<void> importLibrarySvgs() async {
    final files = await _window.pickerMemory.pickFiles(
      PickerLocation.svg,
      extensions: ['svg'],
    );
    if (files.isEmpty) return;
    final result = await prepareSvgBatch([
      for (final file in files) SvgImportFile(file.name, file.readAsBytes),
    ], _window.art);
    if (result.graphics.isNotEmpty) {
      await _window.libraryCubit.addGraphics(result.graphics);
    }
    if (!_window.mounted) return;
    await showDialog<void>(
      context: _window.context,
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
                  _window.localize(AppString.importedGraphics, {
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
    final projectId = _window.editor.state.project.id,
        sceneId = _window.editor.state.scene.id;
    final file = await pickBytes(
      ['png', 'jpg', 'jpeg'],
      memory: _window.pickerMemory,
      location: PickerLocation.image,
    );
    if (file == null || !_window.mounted) return;
    await ImageImportOperation(ImageImport(_window.art), _window.editor).run(
      file.$1,
      file.$2,
      projectId: projectId,
      sceneId: sceneId,
      isOpen: () => _window.mounted,
      beforeAdd: () {
        if (_window.preview) _playback.stop();
      },
    );
  }

  Future<void> imageSettings(Graphic graphic) async {
    final projectId = _window.editor.state.project.id,
        sceneId = _window.editor.state.scene.id;
    final result = await showDialog<Graphic>(
      context: _window.context,
      builder: (_) =>
          ImageElementDialog(graphic: graphic, artworks: _window.art),
    );
    if (result == null ||
        !_window.mounted ||
        _window.editor.state.project.id != projectId ||
        _window.editor.state.scene.id != sceneId) {
      return;
    }
    if (!_window.editor.state.scene.graphics.any((g) => g.id == graphic.id)) {
      return;
    }
    _window.editor.updateGraphic(result);
  }

  Future<void> importSvg({bool addToScene = true}) async {
    final target = SvgImportTarget(_window.editor, () => _window.mounted);
    try {
      final file = await pickBytes(
        ['svg'],
        memory: _window.pickerMemory,
        location: PickerLocation.svg,
      );
      if (file == null) return;
      final warnings = await SvgImport(
        _window.art,
        _window.libraryCubit,
        _window.editor,
      ).run(file.$1, file.$2, target, addToScene: addToScene);
      if (warnings == null || !_window.mounted) return;
      final notice = svgImportNotice(warnings);
      if (notice != null) _window.message(notice);
    } finally {
      await target.dispose();
    }
  }

  Future<void> addAsset(Map<String, dynamic> item) => BuiltInArtworkOperation(
    _window.editor,
    read: _window.widget.readArtwork,
  ).run(item);

  Future<void> textEditor([Graphic? existing]) async {
    final target = TextOperationTarget(
      _window.editor,
      existing,
      () => _window.mounted,
    );
    try {
      final g = await showDialog<Graphic>(
        context: _window.context,
        builder: (_) => TextEditorDialog(
          graphic: existing ?? Graphic(text: '', fontSize: 20),
          editing: existing != null,
          pickFont: () => pickBytes(
            ['ttf', 'otf'],
            memory: _window.pickerMemory,
            location: PickerLocation.font,
          ),
        ),
      );
      final result = await TextOperation(
        _window.art,
        _window.editor,
      ).run(g, target);
      if (result.status == TextOperationStatus.conflict) {
        _window.message(
          'This text changed or was removed. Reopen it to edit the latest version.',
        );
      } else if (result.warnings.isNotEmpty) {
        _window.message(result.warnings.join('\n'));
      }
    } finally {
      await target.dispose();
    }
  }
}

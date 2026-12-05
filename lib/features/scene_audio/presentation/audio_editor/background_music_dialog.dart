import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/use_cases/audio_edit_application.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../l10n/app_strings.dart';
import '../preset_picker/audio_preset_dialog.dart';
import 'widgets/audio_settings_content.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<void> showBackgroundMusicDialog(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory pickerMemory,
}) async {
  var clip = editor.state.project.music;
  if (clip == null) {
    final preset = await showDialog<String>(
      context: context,
      builder: (_) => const AudioPresetDialog(),
    );
    if (preset == null) return;
    if (preset != 'file') {
      final bytes = await rootBundle.load('assets/sounds/writing_$preset.wav');
      clip = AudioClip(
        name: 'writing_$preset.wav',
        data: base64Encode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
        volume: .35,
      );
    }
  }
  if (clip == null) {
    final file = await pickBytes(
      ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
      memory: pickerMemory,
      location: PickerLocation.audio,
    );
    if (file == null) return;
    clip = AudioClip(name: file.$1, data: base64Encode(file.$2));
  }
  double start = clip.trimStart, end = clip.trimEnd, volume = clip.volume;
  final original = clip;
  var drawingOnly = clip.drawingOnly;
  if (!context.mounted) return;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SettingsDialog(
        title: AppText(ctx.l10n.backgroundMusicHeading),
        content: AudioSettingsContent(
          drawingOnly: drawingOnly,
          onDrawingOnly: (value) => refresh(() => drawingOnly = value),
          name: original.name,
          start: start,
          end: end,
          volume: volume,
          onStart: (v) => refresh(() => start = v),
          onEnd: (v) => refresh(() => end = v),
          onVolume: (v) => refresh(() => volume = v),
          onRemove: () => Navigator.pop(ctx, 'remove'),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: AppText(ctx.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: start >= 0 && (end == 0 || end > start)
                ? () => Navigator.pop(ctx, 'apply')
                : null,
            child: AppText(ctx.l10n.apply),
          ),
        ],
      ),
    ),
  );
  applyAudioEdit(
    editor,
    original: original,
    result: result,
    voice: false,
    start: start,
    end: end,
    volume: volume,
    drawingOnly: drawingOnly,
  );
}

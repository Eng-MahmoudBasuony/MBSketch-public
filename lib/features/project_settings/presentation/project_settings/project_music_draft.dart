import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../project_files/data/project_store.dart';
import '../../../../l10n/app_strings.dart';
import '../../../scene_audio/presentation/preset_picker/audio_preset_dialog.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_settings_content.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Returns temporary audio intent only. Project mutations/history belong to
/// the settings session and are committed once with the other settings.
Future<({AudioClip? clip})?> editProjectMusic(
  BuildContext context, {
  required FilePickerMemory picker,
  required AudioClip? original,
}) async {
  var clip = original;
  if (clip == null) {
    final preset = await showDialog<String>(
      context: context,
      builder: (_) => const AudioPresetDialog(),
    );
    if (preset == null || !context.mounted) return null;
    if (preset != 'file') {
      final bytes = await rootBundle.load('assets/sounds/writing_$preset.wav');
      clip = AudioClip(
        name: 'writing_$preset.wav',
        data: base64Encode(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        ),
        volume: .35,
      );
    } else {
      final file = await pickBytes(
        ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
        memory: picker,
        location: PickerLocation.audio,
      );
      if (file == null) return null;
      clip = AudioClip(name: file.$1, data: base64Encode(file.$2));
    }
  }
  if (!context.mounted) return null;
  final source = clip;
  var start = source.trimStart, end = source.trimEnd, volume = source.volume;
  var drawingOnly = source.drawingOnly;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => SettingsDialog(
        title: AppText(ctx.l10n.backgroundMusicHeading),
        content: AudioSettingsContent(
          name: source.name,
          start: start,
          end: end,
          volume: volume,
          drawingOnly: drawingOnly,
          onDrawingOnly: (v) => refresh(() => drawingOnly = v),
          onStart: (v) => refresh(() => start = v),
          onEnd: (v) => refresh(() => end = v),
          onVolume: (v) => refresh(() => volume = v),
          onRemove: () => Navigator.pop(ctx, 'remove'),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx),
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
  if (result == 'remove') return (clip: null);
  if (result != 'apply') return null;
  if (start == source.trimStart &&
      end == source.trimEnd &&
      volume == source.volume &&
      drawingOnly == source.drawingOnly) {
    return (clip: source);
  }
  return (
    clip: AudioClip(
      name: source.name,
      data: source.data,
      beforeLeveling: source.beforeLeveling,
      trimStart: start,
      trimEnd: end,
      volume: volume,
      drawingOnly: drawingOnly,
    ),
  );
}

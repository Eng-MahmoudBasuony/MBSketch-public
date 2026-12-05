import 'package:flutter/material.dart';

import '../../application/audio_clip_preparation.dart';
import '../../application/use_cases/audio_edit_application.dart';
import '../../scene_audio_feature.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../project_files/data/project_store.dart';
import '../preset_picker/audio_preset_dialog.dart';
import 'audio_clip_draft_dialog.dart';

/// Only presents user choices; preparation and document application have their
/// own owners. Project settings can reuse this without applying live history.
Future<AudioClip?> chooseBackgroundMusic(
  BuildContext context, {
  required FilePickerMemory picker,
}) async {
  final preset = await showDialog<String>(
    context: context,
    builder: (_) => const AudioPresetDialog(),
  );
  if (preset == null || !context.mounted) return null;
  if (preset != 'file') return backgroundMusicPreparation.preset(preset);
  final file = await pickBytes(
    ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
    memory: picker,
    location: PickerLocation.audio,
  );
  if (file == null) return null;
  return AudioClipPreparation.file(file.$1, file.$2);
}

Future<void> showBackgroundMusicDialog(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory pickerMemory,
}) async {
  final original =
      editor.state.project.music ??
      await chooseBackgroundMusic(context, picker: pickerMemory);
  if (original == null || !context.mounted || editor.isClosed) return;
  final result = await showAudioClipDraftDialog(context, original);
  if (result == null || !context.mounted || editor.isClosed) return;
  final draft = result.draft;
  applyAudioEdit(
    editor,
    original: original,
    result: result.legacyResult,
    voice: false,
    start: draft.start,
    end: draft.end,
    volume: draft.volume,
    drawingOnly: draft.drawingOnly,
  );
}

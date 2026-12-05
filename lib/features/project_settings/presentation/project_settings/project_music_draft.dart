import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../scene_audio/presentation/audio_editor/background_music_dialog.dart';
import '../../../scene_audio/presentation/audio_editor/audio_clip_draft_dialog.dart';

/// Returns temporary audio intent only. Project mutations/history belong to
/// the settings session and are committed once with the other settings.
Future<({AudioClip? clip})?> editProjectMusic(
  BuildContext context, {
  required FilePickerMemory picker,
  required AudioClip? original,
}) async {
  final source =
      original ?? await chooseBackgroundMusic(context, picker: picker);
  if (source == null || !context.mounted) return null;
  final edit = await showAudioClipDraftDialog(context, source);
  if (edit == null) return null;
  return (clip: edit.clip);
}

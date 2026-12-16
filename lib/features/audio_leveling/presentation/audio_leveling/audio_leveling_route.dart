import 'package:flutter/material.dart';

import '../../../../app/di/audio_leveling_dependencies.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../editor/domain/document/editor_narration_leveling_document.dart';
import '../../domain/narration_leveling_document.dart';
import 'audio_leveling_dialog.dart';

export '../../../../app/di/audio_leveling_dependencies.dart'
    show supportsLoudnessLeveling;

Future<void> showAudioLeveling(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
}) => showNarrationLeveling(
  context,
  document: EditorNarrationLevelingDocument(editor),
  waveforms: waveforms,
);

Future<void> showNarrationLeveling(
  BuildContext context, {
  required NarrationLevelingDocument document,
  required WaveformRepository waveforms,
  String? description,
}) => withAudioLeveling(
  document: document,
  waveforms: waveforms,
  show: (cubit) => showDialog<void>(
    context: context,
    builder: (_) => AudioLevelingDialog(cubit: cubit, description: description),
  ),
);

import 'package:flutter/material.dart';

import '../../../../core/media/audio_playback.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../script_studio/domain/sessions/studio_cubit.dart';
import 'director_cubit.dart';
import 'director_dialog.dart';

Future<void> showVideoDirectorDialog(
  BuildContext context, {
  required DirectorCubit director,
  required StudioCubit studio,
  required EditorCubit editor,
  required FilePickerMemory picker,
  required AudioPlayback audio,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => VideoDirectorDialog(
    director: director,
    studio: studio,
    editor: editor,
    picker: picker,
    audio: audio,
  ),
);

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/di/video_director_dependencies.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'director_navigation.dart';

Future<void> openVideoDirector(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
  required Future<bool> Function() save,
  required Future<void> Function() export,
}) async {
  await withVideoDirector(
    editor: editor,
    save: save,
    export: export,
    show: (projectId, director, studio, previewAudio) async {
      if (!context.mounted || editor.state.project.id != projectId) return;
      await showVideoDirectorDialog(
        context,
        director: director,
        studio: studio,
        editor: editor,
        picker: picker,
        audio: previewAudio,
      );
    },
  );
}

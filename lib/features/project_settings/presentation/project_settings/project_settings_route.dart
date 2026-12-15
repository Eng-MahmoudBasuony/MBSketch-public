import 'package:flutter/material.dart';

import '../../../../app/di/project_settings_dependencies.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'project_settings_dialog.dart';

Future<void> showProjectSettingsDialog(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
}) async {
  final (:cubit, :hand) = createProjectSettings(editor, picker);
  try {
    final route = DialogRoute<void>(
      context: context,
      builder: (_) => ProjectSettingsDialog(
        cubit: cubit,
        picker: picker,
        selectCustomHand: hand.call,
      ),
    );
    await Navigator.of(context).push(route);
    await route.completed;
  } finally {
    await cubit.close();
  }
}

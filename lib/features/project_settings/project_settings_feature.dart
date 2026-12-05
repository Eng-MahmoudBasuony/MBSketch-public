import 'package:flutter/material.dart';

import '../../core/platform/file_picker_memory.dart';
import '../editor/application/editor_cubit.dart';
import 'data/custom_hand_selection.dart';
import 'presentation/project_settings/project_settings_cubit.dart';
import 'presentation/project_settings/project_settings_dialog.dart';

Future<void> showProjectSettingsDialog(
  BuildContext context, {
  required EditorCubit editor,
  required FilePickerMemory picker,
}) async {
  final cubit = ProjectSettingsCubit(editor);
  try {
    final route = DialogRoute<void>(
      context: context,
      builder: (_) => ProjectSettingsDialog(
        cubit: cubit,
        picker: picker,
        selectCustomHand: CustomHandSelection(picker).call,
      ),
    );
    await Navigator.of(context).push(route);
    await route.completed;
  } finally {
    await cubit.close();
  }
}

import 'package:flutter/material.dart';

import '../../../../app/di/artwork_completion_dependencies.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'artwork_completion_navigation.dart';

Future<void> openArtworkCompletion(
  BuildContext context,
  EditorCubit editor,
) async {
  final source = editor.state.project;
  final epoch = editor.documentEpoch, revision = editor.state.revision;
  final scene = editor.state.scene;
  final selected = scene.graphics
      .where((g) => editor.state.selection.contains(g.id))
      .toList();
  if (selected.isEmpty) return;
  await withArtworkCompletion(
    selected: selected,
    show: (cubit) async {
      if (!context.mounted) return;
      await showArtworkCompletionWorkflow(
        context,
        editor: editor,
        source: source,
        scene: scene,
        epoch: epoch,
        revision: revision,
        cubit: cubit,
      );
    },
  );
}

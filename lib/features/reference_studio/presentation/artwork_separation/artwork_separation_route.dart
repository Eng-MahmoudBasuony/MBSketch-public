import 'package:flutter/material.dart';

import '../../../../app/di/artwork_separation_dependencies.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'artwork_separation_navigation.dart';

Future<void> openArtworkSeparation(
  BuildContext context,
  EditorCubit editor,
) async {
  final source = editor.state.project, scene = editor.state.scene;
  final epoch = editor.documentEpoch, revision = editor.state.revision;
  final selected = scene.graphics
      .where((g) => editor.state.selection.contains(g.id))
      .toList();
  if (selected.length != 1) {
    showArtworkSeparationSelectionRequired(context);
    return;
  }
  await withArtworkSeparation(
    selected: selected,
    editor: editor,
    show: (cubit) async {
      if (!context.mounted) return;
      await showArtworkSeparationWorkflow(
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

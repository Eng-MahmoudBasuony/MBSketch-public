import 'package:flutter/material.dart';

import '../../../../app/di/output_variants_dependencies.dart';
import '../../../../core/document/domain/output_variant.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'output_dialog.dart';

Future<OutputVariant?> showOutputPreparation(
  BuildContext context,
  EditorCubit editor,
  ArtworkStore art, {
  OutputVariant? existing,
  int? initialWidth,
  int? initialHeight,
}) async {
  final source = editor.state.project;
  final currentPlan = editor.state.plan;
  final plan = currentPlan != null && identical(currentPlan.project, source)
      ? currentPlan
      : await ProjectPlan.build(source, art);
  if (!context.mounted) return null;
  final session = await createOutputSession();
  try {
    if (!context.mounted) return null;
    session.initialize(source, art, existing: existing);
    return await showOutputPreparationDialog(
      context,
      preview: session.preview,
      draft: session.draft,
      editor: editor,
      art: art,
      audio: session.audio,
      source: source,
      sourcePlan: plan,
      existing: existing,
      initialWidth: initialWidth,
      initialHeight: initialHeight,
    );
  } finally {
    await session.close();
  }
}

import 'package:flutter/material.dart';

import '../editor/application/editor_cubit.dart';
import '../script_studio/data/studio_ai.dart';
import '../script_studio/data/studio_preferences.dart';
import 'application/artwork_generation_session.dart';
import 'application/artwork_completion_cubit.dart';
import 'data/reference_services.dart';
import 'presentation/artwork_completion/artwork_completion_navigation.dart';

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
  final session = await ArtworkGenerationSession.open(
    openPlanner: createStudioAi,
    readPreferredModel: () async =>
        (await PreferencesStudioStore().read())['model'],
    openImages: () async {
      final (_, images) = await createReferenceServices();
      return images;
    },
    retainPlanner: false,
  );
  ArtworkCompletionCubit? ownedDraft;
  try {
    final cubit = ownedDraft = ArtworkCompletionCubit(
      images: session.images,
      vectorizer: createReferenceVectorizer(preserveBackground: true),
      model: session.model,
    );
    await cubit.load(selected);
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
  } finally {
    try {
      try {
        await ownedDraft?.cancel();
      } finally {
        await ownedDraft?.close();
      }
    } finally {
      await session.close();
    }
  }
}

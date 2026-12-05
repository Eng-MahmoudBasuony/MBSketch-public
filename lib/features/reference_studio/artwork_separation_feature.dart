import 'package:flutter/material.dart';

import '../editor/application/editor_cubit.dart';
import '../script_studio/data/studio_ai.dart';
import '../script_studio/data/studio_preferences.dart';
import 'application/artwork_generation_session.dart';
import 'application/artwork_separation_cubit.dart';
import 'data/reference_services.dart';
import 'presentation/artwork_separation/artwork_separation_navigation.dart';
import 'domain/reference_region_policy.dart';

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
  final session = await ArtworkGenerationSession.open(
    openPlanner: createStudioAi,
    readPreferredModel: () async =>
        (await PreferencesStudioStore().read())['model'],
    openImages: () async {
      final (_, images) = await createReferenceServices(
        regionPurpose: ReferenceRegionPurpose.independentConnectors,
      );
      return images;
    },
    retainPlanner: true,
  );
  ArtworkSeparationCubit? ownedDraft;
  try {
    final cubit = ownedDraft = ArtworkSeparationCubit(
      original: selected.single,
      images: session.images,
      planner: session.planner!,
      model: session.model,
      vectorizer: createReferenceVectorizer(),
      artworks: editor.artworks,
    );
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

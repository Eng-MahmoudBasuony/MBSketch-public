import '../../core/document/domain/project.dart';
import '../../features/editor/domain/document/editor_cubit.dart';
import '../../features/reference_studio/data/reference_services.dart';
import '../../features/reference_studio/domain/reference_region_policy.dart';
import '../../features/reference_studio/domain/sessions/artwork_generation_session.dart';
import '../../features/reference_studio/presentation/artwork_separation/artwork_separation_cubit.dart';
import '../../features/script_studio/data/studio_ai.dart';
import '../../features/script_studio/data/studio_preferences.dart';
import 'injection_container.dart';

Future<void> withArtworkSeparation({
  required List<Graphic> selected,
  required EditorCubit editor,
  required Future<void> Function(ArtworkSeparationCubit) show,
}) => DependencyScope.run((scope) async {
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
  scope.onClose(session.close);
  final cubit = ArtworkSeparationCubit(
    original: selected.single,
    images: session.images,
    planner: session.planner!,
    model: session.model,
    vectorizer: createReferenceVectorizer(),
    artworks: editor.artworks,
  );
  scope.onClose(cubit.close);
  scope.onClose(cubit.cancel);
  await show(cubit);
});

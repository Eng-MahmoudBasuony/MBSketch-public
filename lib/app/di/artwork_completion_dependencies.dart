import '../../core/document/domain/project.dart';
import '../../features/reference_studio/data/reference_services.dart';
import '../../features/reference_studio/domain/sessions/artwork_generation_session.dart';
import '../../features/reference_studio/presentation/artwork_completion/artwork_completion_cubit.dart';
import '../../features/script_studio/data/studio_ai.dart';
import '../../features/script_studio/data/studio_preferences.dart';
import 'injection_container.dart';

Future<void> withArtworkCompletion({
  required List<Graphic> selected,

  required Future<void> Function(ArtworkCompletionCubit) show,
}) => DependencyScope.run((scope) async {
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
  scope.onClose(session.close);
  final cubit = ArtworkCompletionCubit(
    images: session.images,
    vectorizer: createReferenceVectorizer(preserveBackground: true),
    model: session.model,
  );

  scope.onClose(cubit.close);
  scope.onClose(cubit.cancel);
  await cubit.load(selected);
  await show(cubit);
});

import '../../design_profiles/domain/profile_generation_snapshot.dart';
import '../../reference_studio/domain/reference_document.dart';
import '../../../core/generation/contracts/studio_ai.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import '../application/use_cases/director_spend_operation.dart';

class DirectorGenerationServices {
  const DirectorGenerationServices({
    required this.planner,
    required this.images,
    required this.spending,
    this.generationSessions,
    this.generationDrafts,
  });
  final ProfileGenerationSessionRepository? generationSessions;
  final ReferenceRepository? generationDrafts;
  final StudioAi planner;
  final ReferenceImageAi images;
  final DirectorSpendOperation spending;
}

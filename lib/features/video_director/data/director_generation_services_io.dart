import '../../design_profiles/domain/profile_generation_snapshot.dart';
import '../../reference_studio/domain/reference_document.dart';
import '../../reference_studio/data/reference_services_io.dart';
import 'director_generation_bundle.dart';

import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../script_studio/data/codex_rpc_client.dart';
import '../../script_studio/data/studio_ai_io.dart';
import '../../reference_studio/data/reference_image_ai_io.dart';
import '../../reference_studio/domain/reference_region_policy.dart';
import '../application/use_cases/director_spend_operation.dart';
import '../domain/director_spend.dart';
import 'director_spend_io.dart';
import 'director_spend_rpc.dart';

/// Actual director composition: all three real connections share one durable
/// operation. The image service owns its separate segmentation client; the
/// StudioCubit owns the planner; the dialog composition owns the budget stream.
DirectorGenerationServices composeDirectorGenerationServices({
  required DirectorSpendRepository repository,
  required Directory home,
  required String projectId,
  required CodexRpc plannerRpc,
  required CodexRpc segmenterRpc,
  required CodexRpc imageRpc,
  ProfileGenerationSessionRepository? generationSessions,
  ReferenceRepository? generationDrafts,
}) {
  final spending = DirectorSpendOperation(repository, scopeId: projectId);
  final planner = LocalStudioAi(
    DirectorSpendRpc(plannerRpc, spending, DirectorSpendKind.text),
  );
  final images = CodexReferenceImageAi(
    DirectorSpendRpc(imageRpc, spending, DirectorSpendKind.image),
    home: home,
    segmenter: LocalStudioAi(
      DirectorSpendRpc(segmenterRpc, spending, DirectorSpendKind.text),
    ),
    regionPurpose: ReferenceRegionPurpose.completeTeachingUnits,
  );
  return DirectorGenerationServices(
    planner: planner,
    generationSessions: generationSessions,
    generationDrafts: generationDrafts,
    images: images,
    spending: spending,
  );
}

Future<DirectorGenerationServices> createDirectorGenerationServices(
  String projectId,
) async {
  final support = await getApplicationSupportDirectory();
  final home = Directory('${support.path}/Script Studio/codex');
  final drafts = FileReferenceRepository(
    Directory('${support.path}/Video Director/Generation Drafts'),
  );
  return composeDirectorGenerationServices(
    generationSessions: drafts,
    generationDrafts: drafts,
    projectId: projectId,
    home: home,
    repository: FileDirectorSpendRepository(
      Directory('${support.path}/Video Director/Operations'),
    ),
    plannerRpc: CodexRpcClient(home: home),
    segmenterRpc: CodexRpcClient(home: home),
    imageRpc: CodexRpcClient(home: home, imageGeneration: true),
  );
}

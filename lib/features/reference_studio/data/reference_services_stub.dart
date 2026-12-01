import '../application/ports/reference_vectorizer.dart';
import '../domain/reference_document.dart';
import '../../../core/generation/contracts/reference_image_ai.dart';
import '../domain/reference_region_policy.dart';

Future<(ReferenceRepository, ReferenceImageAi)> createReferenceServices({
  ReferenceRegionPurpose regionPurpose = ReferenceRegionPurpose.editableLayers,
}) async => throw UnsupportedError('Desktop only');

ReferenceVectorizer createReferenceVectorizer({
  bool preserveBackground = false,
}) => throw UnsupportedError('Desktop only');

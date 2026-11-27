import 'reference_vectorizer.dart';
import 'reference_document.dart';
import 'reference_image_ai.dart';
import 'reference_region_policy.dart';

Future<(ReferenceRepository, ReferenceImageAi)> createReferenceServices({
  ReferenceRegionPurpose regionPurpose = ReferenceRegionPurpose.editableLayers,
}) async => throw UnsupportedError('Desktop only');

ReferenceVectorizer createReferenceVectorizer({
  bool preserveBackground = false,
}) => throw UnsupportedError('Desktop only');

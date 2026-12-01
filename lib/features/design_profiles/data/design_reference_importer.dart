import 'dart:typed_data';

import '../../../core/media/images/reference_analysis_image_normalizer.dart';
import '../domain/design_profile.dart';

/// Reuses the existing bounded decoder/PNG normalizer. Neither the original
/// filename nor a codec/native image is retained by a profile snapshot.
class DesignReferenceImporter {
  const DesignReferenceImporter();
  Future<DesignReference> import(String name, Uint8List bytes) async {
    final png = await normalizeReferenceAnalysisImage(bytes);
    return DesignReference(name: name, png: png);
  }
}

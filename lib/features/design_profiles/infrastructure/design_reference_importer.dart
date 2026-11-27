import 'dart:typed_data';

import '../../video_director/domain/director_reference.dart';
import '../../video_director/infrastructure/director_images.dart';
import '../domain/design_profile.dart';

/// Reuses the existing bounded decoder/PNG normalizer. Neither the original
/// filename nor a codec/native image is retained by a profile snapshot.
class DesignReferenceImporter {
  const DesignReferenceImporter();
  Future<DesignReference> import(String name, Uint8List bytes) async {
    final image = await const DirectorImages().normalize(
      DirectorImageRole.style,
      name,
      bytes,
    );
    return DesignReference(name: name, png: image.png);
  }
}

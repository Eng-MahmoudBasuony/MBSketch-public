import '../../../core/media/images/reference_analysis_image_limits.dart';

import 'dart:typed_data';

enum DirectorImageRole { target, style }

enum DirectorEditScope { request, selection, scene }

enum DirectorArtworkMode { vector, referenceImage }

/// Temporary, normalized image data. Conversation persistence never embeds it.
class DirectorReference {
  DirectorReference(this.role, this.name, Uint8List png)
    : png = Uint8List.fromList(png).asUnmodifiableView();
  final DirectorImageRole role;
  final String name;
  final Uint8List png;
}

const directorImageByteLimit = referenceAnalysisImageByteLimit;
const directorImagePixelLimit = referenceAnalysisImagePixelLimit;
const directorAnalysisEdge = referenceAnalysisImageEdge;
const directorRevisionLimit = 40;

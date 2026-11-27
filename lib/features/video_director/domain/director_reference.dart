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

const directorImageByteLimit = 10 * 1024 * 1024;
const directorImagePixelLimit = 16000000;
const directorAnalysisEdge = 1024;
const directorRevisionLimit = 40;

import '../../../core/document/domain/project_json_values.dart' show freezeSource;
import 'video_annotation_document.dart';

/// Immutable envelope retains unknown extension fields across edited saves.
/// Media bookmarks are opaque metadata; they never establish source identity.
class VideoDocumentFile {
  VideoDocumentFile(this.document, {Map<String, dynamic> original = const {}})
    : original = freezeSource(original);
  VideoDocumentFile._(this.document, this.original);
  final VideoAnnotationDocument document;
  final Map<String, dynamic> original;
  VideoDocumentFile withDocument(VideoAnnotationDocument value) {
    if (value.id != document.id) {
      throw ArgumentError('Different document identity.');
    }
    return VideoDocumentFile._(value, original);
  }
}

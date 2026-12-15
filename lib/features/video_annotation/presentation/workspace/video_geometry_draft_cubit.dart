import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/sessions/video_document_cubit.dart';
import '../../domain/video_annotation_document.dart';
import '../../domain/video_annotation_edits.dart';
import '../../domain/video_source.dart';

/// Borrows committed history; owns only the temporary geometry being inspected.
/// Fields never rebuild playback plans. Apply retains unrelated current edits and
/// rejects source/item replacement instead of overwriting an intervening change.
class VideoGeometryDraftCubit extends Cubit<VideoAnnotation> {
  VideoGeometryDraftCubit({
    required this.owner,
    required VideoAnnotation annotation,
  }) : original = annotation,
       documentId = owner.state.document.id,
       source = owner.state.document.source,
       super(annotation) {
    _validate();
  }
  final VideoDocumentCubit owner;
  final VideoAnnotation original;
  final String documentId;
  final VideoSource source;

  void _validate() {
    final document = owner.state.document;
    if (owner.isClosed ||
        document.id != documentId ||
        !identical(source, document.source) ||
        !document.annotations.any((a) => identical(a, original))) {
      throw StateError('Annotation geometry changed during editing.');
    }
  }

  void edit({
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
  }) {
    _validate();
    emit(
      VideoAnnotationEdits.changeGeometry(
        state,
        x: x,
        y: y,
        width: width,
        height: height,
        rotation: rotation,
      ),
    );
  }

  bool apply() {
    _validate();
    final document = owner.state.document;
    final geometry = state.graphic;
    final next = VideoAnnotationEdits.changeGeometry(
      original,
      x: geometry.x,
      y: geometry.y,
      width: geometry.width,
      height: geometry.height,
      rotation: geometry.rotation,
    );
    if (identical(next, original)) return false;
    return owner.commit(
      document.copyWith(
        annotations: [
          for (final annotation in document.annotations)
            identical(annotation, original) ? next : annotation,
        ],
      ),
    );
  }
}

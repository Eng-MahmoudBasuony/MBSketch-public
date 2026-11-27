import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/annotation_timing.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_source.dart';
import 'video_annotation_edits.dart';
import 'video_document_cubit.dart';

class VideoTimingDraftState {
  const VideoTimingDraftState({required this.timing, required this.conflicts});
  final AnnotationTiming timing;
  final List<AnnotationTimingConflict> conflicts;
}

/// An explicit property-edit session. Local numeric changes have no history or
/// playback preparation side effects. Apply validates the edited item identity
/// while retaining unrelated changes made during the session.
class VideoTimingDraftCubit extends Cubit<VideoTimingDraftState> {
  VideoTimingDraftCubit({
    required this.owner,
    required VideoAnnotation annotation,
  }) : original = annotation,
       documentId = owner.state.document.id,
       source = owner.state.document.source,
       super(
         VideoTimingDraftState(
           timing: annotation.timing,
           conflicts: owner.state.document.annotationConflicts,
         ),
       ) {
    _validate();
  }
  final VideoDocumentCubit owner;
  final VideoAnnotation original;
  final String documentId;
  final VideoSource source;

  void _validate() {
    final current = owner.state.document;
    if (owner.isClosed ||
        current.id != documentId ||
        !identical(current.source, source) ||
        !current.annotations.any((a) => identical(a, original))) {
      throw StateError('Annotation properties changed during editing.');
    }
  }

  void update(AnnotationTiming timing) {
    _validate();
    final preview = VideoAnnotationEdits.retime(
      owner.state.document,
      original.id,
      timing,
    );
    emit(
      VideoTimingDraftState(
        timing: timing,
        conflicts: preview.annotationConflicts,
      ),
    );
  }

  /// Merge each intent against the latest draft, even before BlocBuilder has
  /// delivered its next frame. Rapid edits must not restore an older field.
  void edit({
    Duration? start,
    Duration? drawDuration,
    Duration? hold,
    Duration? exitDuration,
    bool? disappear,
  }) {
    final current = state.timing;
    final enabled = disappear ?? current.hold != null;
    update(
      AnnotationTiming(
        start: start ?? current.start,
        drawDuration: drawDuration ?? current.drawDuration,
        hold: enabled ? hold ?? current.hold ?? Duration.zero : null,
        exitDuration: enabled
            ? exitDuration ?? current.exitDuration
            : Duration.zero,
      ),
    );
  }

  bool apply() {
    _validate();
    return owner.commit(
      VideoAnnotationEdits.retime(
        owner.state.document,
        original.id,
        state.timing,
      ),
    );
  }
}

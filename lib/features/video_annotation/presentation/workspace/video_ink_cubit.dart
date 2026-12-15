import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/artwork.dart';
import '../../domain/video_annotation_document.dart';
import '../../domain/video_ink_plan.dart';

class VideoInkState {
  const VideoInkState({this.plan, this.preparing = false, this.error});
  final VideoInkPlan? plan;
  final bool preparing;
  final Object? error;
}

/// The route owns preparation, separately from committed document history and
/// native playback. It borrows the store and never disposes shared artwork.
class VideoInkCubit extends Cubit<VideoInkState> {
  VideoInkCubit(this.store) : super(const VideoInkState());
  final ArtworkStore store;
  int _generation = 0;

  Future<void> prepare(VideoAnnotationDocument document) async {
    if (isClosed) return;
    if (identical(state.plan?.document, document) && !state.preparing) return;
    final token = ++_generation;
    final previous = state.plan;
    emit(VideoInkState(plan: previous, preparing: true));
    try {
      final plan = await VideoInkPlan.prepare(
        document,
        store,
        previous: previous,
        isCurrent: () => !isClosed && token == _generation,
      );
      if (!isClosed && token == _generation) emit(VideoInkState(plan: plan));
    } catch (error) {
      if (!isClosed && token == _generation) {
        emit(VideoInkState(plan: previous, error: error));
      }
    }
  }

  @override
  Future<void> close() {
    ++_generation;
    return super.close();
  }
}

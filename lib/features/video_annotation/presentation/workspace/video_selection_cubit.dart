import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/sessions/video_document_cubit.dart';

/// Owns only editor selection. IDs survive geometry/history edits and never
/// enter persistence or playback preparation. Borrowed document is not closed.
class VideoSelectionCubit extends Cubit<String?> {
  VideoSelectionCubit(this.document) : super(null) {
    _changes = document.stream.listen((_) {
      if (state != null && !_contains(state!)) emit(null);
    });
  }
  final VideoDocumentCubit document;
  late final StreamSubscription<VideoDocumentState> _changes;
  bool _contains(String id) =>
      document.state.document.annotations.any((a) => a.id == id);
  void select(String? id) {
    if (isClosed) return;
    if (id != null && !_contains(id)) {
      throw ArgumentError('Unknown annotation.');
    }
    if (state != id) emit(id);
  }

  @override
  Future<void> close() async {
    await _changes.cancel();
    await super.close();
  }
}

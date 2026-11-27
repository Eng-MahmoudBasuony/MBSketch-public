import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum FeedbackKind { info, success, warning, error, progress }

@immutable
class FeedbackNotice {
  const FeedbackNotice({
    required this.id,
    required this.message,
    this.kind = FeedbackKind.info,
    this.actionLabel,
    this.onAction,
    this.progress,
    this.persistent = false,
  });
  final String id, message;
  final FeedbackKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double? progress;
  final bool persistent;
  Duration? get duration =>
      persistent || kind == FeedbackKind.error || kind == FeedbackKind.progress
      ? null
      : Duration(
          seconds: onAction == null && kind != FeedbackKind.warning ? 3 : 8,
        );
}

/// Presentation-only state. Stable IDs update operations without queuing stale
/// notifications; no project data or operation cancellation lives here.
class AppFeedbackCubit extends Cubit<List<FeedbackNotice>> {
  AppFeedbackCubit() : super(const []);
  final _timers = <String, Timer>{};
  final _paused = <String>{};
  void show(FeedbackNotice notice) {
    if (isClosed) return;
    final items = [...state];
    final index = items.indexWhere((n) => n.id == notice.id);
    if (index < 0) {
      items.add(notice);
    } else {
      items[index] = notice;
    }
    emit(List.unmodifiable(items));
    _schedule(notice);
  }

  void _schedule(FeedbackNotice notice) {
    _timers.remove(notice.id)?.cancel();
    if (!_paused.contains(notice.id) && notice.duration != null) {
      _timers[notice.id] = Timer(notice.duration!, () => dismiss(notice.id));
    }
  }

  void pause(String id, bool paused) {
    if (paused) {
      _paused.add(id);
      _timers.remove(id)?.cancel();
    } else {
      _paused.remove(id);
      final notice = state.where((n) => n.id == id).firstOrNull;
      if (notice != null) _schedule(notice);
    }
  }

  void dismiss(String id) {
    _timers.remove(id)?.cancel();
    _paused.remove(id);
    if (!isClosed) emit(List.unmodifiable(state.where((n) => n.id != id)));
  }

  @override
  Future<void> close() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    return super.close();
  }
}

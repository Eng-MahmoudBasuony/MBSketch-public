import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/sessions/video_playback_cubit.dart';

/// UI-owned paint invalidation bridge; no document or preparation work runs here.
class VideoPlaybackRepaint extends ChangeNotifier {
  VideoPlaybackRepaint(this.playback) {
    _subscription = playback.stream.listen((_) => notifyListeners());
  }
  final VideoPlaybackCubit playback;
  late final StreamSubscription<VideoPlaybackState> _subscription;
  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

part of 'element_exit_dialog.dart';

extension _ExitPlayback on _ElementExitDialogState {
  Future<void> _preparePreview() async {
    playback.stop();
    await draft.prepare();
    if (!mounted) return;
    final plan = draft.state.preview;
    if (plan != null && plan.duration > 0) {
      final cue = plan.graphics
          .where((g) => draft.ids.contains(g.graphic.id))
          .firstOrNull;
      playback.value = ((cue?.exit?.start ?? cue?.start ?? 0) / plan.duration)
          .clamp(0.0, 1.0);
    }
  }

  void _togglePlayback(ScenePlan plan) {
    if (playback.isAnimating) {
      _pause();
      return;
    }
    final cues = plan.graphics.where((g) => draft.ids.contains(g.graphic.id));
    final first = cues.firstOrNull;
    if (first == null) return;
    var end = 0.0;
    for (final cue in cues) {
      if (cue.playbackEnd > end) {
        end = cue.playbackEnd;
      }
    }
    final target = ((end + .5) / plan.duration).clamp(0.0, 1.0);
    if (playback.value >= target) {
      playback.value = ((first.exit?.start ?? first.start) / plan.duration)
          .clamp(0.0, 1.0);
    }
    playback.animateTo(
      target,
      duration: Duration(
        microseconds:
            ((target - playback.value) *
                    plan.duration *
                    Duration.microsecondsPerSecond)
                .round(),
      ),
    );
  }
}

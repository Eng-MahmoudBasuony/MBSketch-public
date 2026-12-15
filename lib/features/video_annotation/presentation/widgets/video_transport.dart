import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../timeline_view/presentation/timeline/timeline_time_label.dart';
import '../../domain/sessions/video_playback_cubit.dart';
import 'video_playback_repaint.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Painted progress follows every media tick; only readable text is throttled.
/// A scrub is local UI state and issues one exact seek when the gesture ends.
class VideoTransport extends StatefulWidget {
  const VideoTransport({super.key, required this.playback});
  final VideoPlaybackCubit playback;
  @override
  State<VideoTransport> createState() => _VideoTransportState();
}

class _VideoTransportState extends State<VideoTransport> {
  static const labelIntervalUs =
      100000; // 10 Hz text; paint remains unthrottled.
  late VideoPlaybackRepaint frames;
  Duration? draft;
  @override
  void initState() {
    super.initState();
    frames = VideoPlaybackRepaint(widget.playback);
  }

  @override
  void didUpdateWidget(VideoTransport old) {
    super.didUpdateWidget(old);
    if (!identical(old.playback, widget.playback)) {
      frames.dispose();
      frames = VideoPlaybackRepaint(widget.playback);
      draft = null;
    }
  }

  @override
  void dispose() {
    frames.dispose();
    super.dispose();
  }

  void step(int delta) {
    final source = widget.playback.state.source;
    if (source == null) return;
    final index = (source.frameIndexAt(widget.playback.state.position) + delta)
        .clamp(0, source.frameTimes.length - 1);
    widget.playback.seekTo(source.frameTimes[index]);
  }

  void preview(double x, double width) {
    final source = widget.playback.state.source;
    if (source == null || width <= 0) return;
    setState(
      () => draft = Duration(
        microseconds: (source.duration.inMicroseconds * (x / width).clamp(0, 1))
            .round(),
      ),
    );
  }

  void finish() {
    final position = draft;
    setState(() => draft = null);
    if (position != null) widget.playback.seekTo(position);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoPlaybackCubit, VideoPlaybackState>(
    bloc: widget.playback,
    buildWhen: (a, b) =>
        a.phase != b.phase ||
        !identical(a.source, b.source) ||
        a.position.inMicroseconds ~/ labelIntervalUs !=
            b.position.inMicroseconds ~/ labelIntervalUs,
    builder: (context, state) {
      final ready =
          state.surface != null &&
          state.frame != null &&
          state.phase != VideoPlaybackPhase.loading &&
          state.phase != VideoPlaybackPhase.pausing &&
          state.phase != VideoPlaybackPhase.seeking &&
          state.phase != VideoPlaybackPhase.failed;
      final position = draft ?? state.position;
      double seconds(Duration time) =>
          time.inMicroseconds / Duration.microsecondsPerSecond;
      return Row(
        children: [
          AppIconButton(
            tooltip: context.l10n.previousVideoFrame,
            onPressed: ready ? () => step(-1) : null,
            icon: const Icon(Icons.skip_previous),
          ),
          AppIconButton(
            tooltip: (state.phase == VideoPlaybackPhase.playing
                ? context.l10n.pause
                : context.l10n.play),
            onPressed: ready
                ? () => state.phase == VideoPlaybackPhase.playing
                      ? widget.playback.pause()
                      : widget.playback.play()
                : null,
            icon: Icon(
              state.phase == VideoPlaybackPhase.playing
                  ? Icons.pause
                  : Icons.play_arrow,
            ),
          ),
          AppIconButton(
            tooltip: context.l10n.nextVideoFrame,
            onPressed: ready ? () => step(1) : null,
            icon: const Icon(Icons.skip_next),
          ),
          AppText(
            '${timelineTimeLabel(seconds(position))} / ${timelineTimeLabel(seconds(state.source?.duration ?? Duration.zero))}',
          ),
          const SizedBox(width: 16),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Semantics(
                label: context.l10n.videoPosition,
                slider: true,
                value: timelineTimeLabel(seconds(position)),
                increasedValue: ready
                    ? timelineTimeLabel(
                        seconds(
                          state.source!.frameTimes[(state.source!.frameIndexAt(
                                    state.position,
                                  ) +
                                  1)
                              .clamp(0, state.source!.frameTimes.length - 1)],
                        ),
                      )
                    : null,
                decreasedValue: ready
                    ? timelineTimeLabel(
                        seconds(
                          state.source!.frameTimes[(state.source!.frameIndexAt(
                                    state.position,
                                  ) -
                                  1)
                              .clamp(0, state.source!.frameTimes.length - 1)],
                        ),
                      )
                    : null,
                onIncrease: ready ? () => step(1) : null,
                onDecrease: ready ? () => step(-1) : null,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: ready
                      ? (d) => preview(d.localPosition.dx, constraints.maxWidth)
                      : null,
                  onTapUp: ready ? (_) => finish() : null,
                  onTapCancel: () => setState(() => draft = null),
                  onHorizontalDragUpdate: ready
                      ? (d) => preview(d.localPosition.dx, constraints.maxWidth)
                      : null,
                  onHorizontalDragEnd: ready ? (_) => finish() : null,
                  onHorizontalDragCancel: () => setState(() => draft = null),
                  child: SizedBox(
                    height: 40,
                    child: CustomPaint(
                      painter: _ProgressPainter(
                        frames,
                        draft,
                        Theme.of(context).colorScheme,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.frames, this.draft, ColorScheme colors)
    : background = Paint()..color = colors.outlineVariant,
      foreground = Paint()..color = colors.primary,
      super(repaint: frames);
  final VideoPlaybackRepaint frames;
  final Duration? draft;
  final Paint background, foreground;
  @override
  void paint(Canvas canvas, Size size) {
    final state = frames.playback.state;
    final duration = state.source?.duration.inMicroseconds ?? 0;
    final progress = duration == 0
        ? 0.0
        : ((draft ?? state.position).inMicroseconds / duration).clamp(0.0, 1.0);
    final y = size.height / 2;
    canvas.drawRect(Rect.fromLTWH(0, y - 2, size.width, 4), background);
    canvas.drawRect(
      Rect.fromLTWH(0, y - 2, size.width * progress, 4),
      foreground,
    );
    canvas.drawCircle(Offset(size.width * progress, y), 6, foreground);
  }

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      old.frames != frames ||
      old.draft != draft ||
      old.background.color != background.color ||
      old.foreground.color != foreground.color;
}

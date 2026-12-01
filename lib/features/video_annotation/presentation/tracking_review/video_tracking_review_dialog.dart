import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../application/tracking_session_cubit.dart';
import '../../application/video_tracking_preview.dart';
import '../../application/video_tracking_review.dart';
import '../../application/video_workspace_session.dart';
import '../../application/video_playback_cubit.dart';
import '../../domain/annotation_timing.dart';
import '../../domain/tracking_region.dart';
import '../widgets/video_ink_viewport.dart';
import '../widgets/video_transport.dart';
import '../widgets/video_tracking_outline.dart';
import 'widgets/video_tracking_correction_surface.dart';
import '../widgets/video_dialog_viewport.dart';

/// Ownership of review transfers for this dialog. The workspace, player and
/// artwork remain borrowed. Dismissal cancels analysis and waits for preparation.
Future<bool> showVideoTrackingReviewDialog(
  BuildContext context, {
  required VideoWorkspaceSession session,
  required VideoTrackingReview review,
}) async {
  final preview = VideoTrackingPreview(
    review: review,
    artwork: session.artwork,
  );
  try {
    final applied = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ReviewDialog(session: session, review: review, preview: preview),
    );
    if (applied == true) session.editing.selectTarget(review.target.id);
    return applied == true;
  } finally {
    try {
      await review.close();
    } finally {
      await preview.close();
    }
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({
    required this.session,
    required this.review,
    required this.preview,
  });
  final VideoWorkspaceSession session;
  final VideoTrackingReview review;
  final VideoTrackingPreview preview;
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late Duration start = widget.review.target.anchorTime;
  late Duration end = widget.session.document.state.document.source.duration;
  final invalid = <String>{};
  bool failed = false;
  bool stale = false;
  bool busy = false;
  Duration? correctionFrame;
  int correctionScope = 0;

  Future<void> correctRegion(Duration frame, TrackingRegion region) async {
    if (busy || stale) return;
    final playback = widget.session.media.playback.state;
    if (playback.phase != VideoPlaybackPhase.paused ||
        playback.frame?.presentationTime != frame) {
      return;
    }
    setState(() => busy = true);
    try {
      widget.review.correctRegion(frame, region);
      await widget.preview.refresh();
      if (mounted) {
        setState(() {
          correctionFrame = null;
          start = frame;
          failed = widget.preview.ink.state.error != null;
        });
      }
    } on ArgumentError {
      if (mounted) setState(() => failed = true);
    } on StateError {
      if (mounted) setState(() => stale = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> analyze() async {
    if (busy || invalid.isNotEmpty || stale) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await widget.review.analyze(start, end);
      if (!mounted) return;
      if (widget.review.analysis.state.phase == TrackingAnalysisPhase.failed) {
        setState(() => failed = true);
      } else if (widget.review.analysis.state.path != null) {
        await widget.preview.refresh();
        if (mounted && widget.preview.ink.state.error != null) {
          setState(() => failed = true);
        }
      }
    } on ArgumentError {
      if (mounted) setState(() => failed = true);
    } on StateError {
      if (mounted) setState(() => stale = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void apply() {
    if (busy || stale) return;
    try {
      widget.review.apply();
      Navigator.of(context).pop(true);
    } on StateError {
      setState(() => stale = true);
    }
  }

  Widget secondsField(
    String label,
    Duration value,
    ValueChanged<Duration> changed,
  ) => NumericField(
    label: label,
    value: value.inMicroseconds / Duration.microsecondsPerSecond,
    enabled: !busy && !stale,
    validator: (text) =>
        AnnotationTiming.durationFromSeconds(double.tryParse(text ?? '')) !=
            null
        ? null
        : context.tr('Enter a non-negative duration.'),
    onValidityChanged: (valid) => setState(() {
      if (valid) {
        invalid.remove(label);
      } else {
        invalid.add(label);
      }
    }),
    onChanged: (seconds) {
      final duration = AnnotationTiming.durationFromSeconds(seconds);
      if (duration != null) changed(duration);
    },
  );
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TrackingSessionCubit, TrackingSessionState>(
    bloc: widget.review.analysis,
    builder: (context, state) {
      final path = state.path;
      return AlertDialog(
        title: Text(context.tr('Review tracking')),
        content: SizedBox(
          width: 800,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VideoDialogViewport(
                  aspectRatio:
                      widget.session.document.state.document.source.width /
                      widget.session.document.state.document.source.height,
                  child:
                      BlocSelector<
                        VideoPlaybackCubit,
                        VideoPlaybackState,
                        bool
                      >(
                        bloc: widget.session.media.playback,
                        selector: (media) =>
                            correctionFrame != null &&
                            media.phase == VideoPlaybackPhase.paused &&
                            media.frame?.presentationTime == correctionFrame,
                        builder: (_, enabled) => VideoTrackingCorrectionSurface(
                          key: ValueKey(correctionScope),
                          source: widget.session.document.state.document.source,
                          frame:
                              correctionFrame ??
                              widget.review.target.anchorTime,
                          enabled: enabled && !busy && !stale,
                          onRegion: (region) {
                            final frame = correctionFrame;
                            if (enabled && frame != null) {
                              correctRegion(frame, region);
                            }
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoInkViewport(
                                playback: widget.session.media.playback,
                                ink: widget.preview.ink,
                                renderer: widget.session.renderer,
                              ),
                              if (path != null)
                                VideoTrackingOutline(
                                  playback: widget.session.media.playback,
                                  target: widget.review.target.withPath(path),
                                ),
                            ],
                          ),
                        ),
                      ),
                ),
                VideoTransport(playback: widget.session.media.playback),
                BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
                  bloc: widget.session.media.playback,
                  selector: (media) => media.phase == VideoPlaybackPhase.paused,
                  builder: (_, paused) => OutlinedButton.icon(
                    onPressed: paused && path != null && !busy && !stale
                        ? () {
                            setState(() {
                              correctionScope++;
                              correctionFrame = widget
                                  .session
                                  .media
                                  .playback
                                  .state
                                  .frame!
                                  .presentationTime;
                            });
                          }
                        : null,
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    label: Text(context.tr('Correct target on this frame')),
                  ),
                ),
                if (correctionFrame != null)
                  Text(
                    context.tr(
                      'Draw a box around the same target on the paused frame. Only this frame is corrected; reanalyse from here to update the following interval.',
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: secondsField('Start (s)', start, (duration) {
                        final source =
                            widget.session.document.state.document.source;
                        // Explicit source-frame snapping is shown in the numeric field;
                        // no tracking timestamp is reconstructed from an average FPS.
                        setState(
                          () => start = duration < source.duration
                              ? source.frameAt(duration)
                              : duration,
                        );
                      }),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: secondsField(
                        'End (s)',
                        end,
                        (duration) => setState(() => end = duration),
                      ),
                    ),
                  ],
                ),
                Text(
                  context.tr(
                    'Only this interval is analysed. Manual corrections and other intervals are preserved.',
                  ),
                ),
                if (path != null)
                  Text(
                    context
                        .tr('Valid tracking frames: {valid} / {total}')
                        .replaceAll('{valid}', '${path.validSampleCount}')
                        .replaceAll('{total}', '${path.samples.length}'),
                  ),
                if (busy) const LinearProgressIndicator(),
                if (failed)
                  Text(
                    context.tr(
                      'Tracking could not be prepared. Check the selected interval and retry.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (stale)
                  Text(
                    context.tr(
                      'The target or video changed. Reopen tracking review.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancel')),
          ),
          if (busy)
            TextButton(
              onPressed: widget.review.cancelAnalysis,
              child: Text(context.tr('Cancel analysis')),
            ),
          if (!busy)
            OutlinedButton(
              onPressed: invalid.isEmpty && !stale ? analyze : null,
              child: Text(context.tr('Analyse interval')),
            ),
          FilledButton(
            onPressed:
                !busy &&
                    !stale &&
                    !failed &&
                    path != null &&
                    widget.preview.ink.state.plan != null &&
                    widget.preview.ink.state.error == null
                ? apply
                : null,
            child: Text(context.tr('Apply')),
          ),
        ],
      );
    },
  );
}

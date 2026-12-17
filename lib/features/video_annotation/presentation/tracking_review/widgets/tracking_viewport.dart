part of '../video_tracking_review_dialog.dart';

class _TrackingViewport extends StatelessWidget {
  const _TrackingViewport({
    required this.session,
    required this.review,
    required this.preview,
    required this.path,
    required this.correctionFrame,
    required this.correctionScope,
    required this.enabled,
    required this.correctRegion,
  });
  final VideoWorkspaceSession session;
  final VideoTrackingReview review;
  final VideoTrackingPreview preview;
  final TrackingPath? path;
  final Duration? correctionFrame;
  final int correctionScope;
  final bool enabled;
  final void Function(Duration, TrackingRegion) correctRegion;
  @override
  Widget build(BuildContext context) {
    final path = this.path;
    final source = session.document.state.document.source;
    return VideoDialogViewport(
      aspectRatio: source.width / source.height,
      child: BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
        bloc: session.media.playback,
        selector: (media) =>
            correctionFrame != null &&
            media.phase == VideoPlaybackPhase.paused &&
            media.frame?.presentationTime == correctionFrame,
        builder: (_, enabled) => VideoTrackingCorrectionSurface(
          key: ValueKey(correctionScope),
          source: source,
          frame: correctionFrame ?? review.target.anchorTime,
          enabled: enabled && this.enabled,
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
                playback: session.media.playback,
                ink: preview.ink,
                renderer: session.renderer,
              ),
              if (path != null)
                VideoTrackingOutline(
                  playback: session.media.playback,
                  target: review.target.withPath(path),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

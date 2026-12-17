part of '../video_tracking_review_dialog.dart';

class _TrackingStatus extends StatelessWidget {
  const _TrackingStatus({
    required this.path,
    required this.busy,
    required this.failed,
    required this.stale,
  });
  final TrackingPath? path;
  final bool busy, failed, stale;
  @override
  Widget build(BuildContext context) {
    final path = this.path;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(
          context
              .l10n
              .onlyIntervalAnalysedManualCorrectionsOtherIntervalsPreserved,
        ),
        if (path != null)
          AppText(
            context.l10n.validTrackingFrames(
              path.validSampleCount,
              path.samples.length,
            ),
          ),
        if (busy) const AppLinearProgressIndicator(),
        if (failed)
          AppText(
            context.l10n.trackingCouldNotPreparedCheckSelectedIntervalRetry,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (stale)
          AppText(
            context.l10n.targetVideoChangedReopenTrackingReview,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}

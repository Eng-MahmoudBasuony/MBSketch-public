part of 'timeline_strip.dart';

/// The strip owns scroll and drag sessions. This viewport owns keyboard
/// panning, vertical layout, labels and the non-interactive playhead overlay.
class _FittedTimelineViewport extends StatelessWidget {
  const _FittedTimelineViewport({
    required this.strip,
    required this.viewportWidth,
    required this.vertical,
    required this.onMetricsChanged,
    required this.tracks,
  });
  final TimelineStrip strip;
  final double viewportWidth;
  final ScrollController vertical;
  final VoidCallback onMetricsChanged;
  final Widget tracks;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final view = strip.view!.state;
    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
            event.logicalKey == LogicalKeyboardKey.arrowRight) {
          strip.view!.pan(
            view.start +
                view.span *
                    (event.logicalKey == LogicalKeyboardKey.arrowLeft
                        ? -.1
                        : .1),
          );
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            if (notification.metrics.axis == Axis.horizontal) {
              onMetricsChanged();
            }
            return false;
          },
          child: Scrollbar(
            thumbVisibility: true,
            controller: vertical,
            child: SingleChildScrollView(
              controller: vertical,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TimelineTrackLabels(strip, viewportWidth),
                  Expanded(
                    child: SizedBox(
                      height: 276,
                      child: Stack(
                        children: [
                          tracks,
                          if (strip.previewRange != null || strip.clock != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              height: 260,
                              child: IgnorePointer(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: TimelineOverlayPainter(
                                      strip.clock,
                                      strip.clockOffset,
                                      view,
                                      strip.previewRange,
                                      colors.primary,
                                      colors.error,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

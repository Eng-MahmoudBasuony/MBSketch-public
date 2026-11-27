import 'package:flutter/material.dart';

/// Reserve room for timing, transport and review actions even for tall video.
/// Aspect ratio is retained: drawing coordinates use the fitted child's width.
class VideoDialogViewport extends StatelessWidget {
  const VideoDialogViewport({
    super.key,
    required this.aspectRatio,
    required this.child,
  });
  final double aspectRatio;
  final Widget child;
  static const availableHeightFraction = .45;
  @override
  Widget build(BuildContext context) {
    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    return SizedBox(
      height: availableHeight * availableHeightFraction,
      child: Center(
        child: AspectRatio(aspectRatio: aspectRatio, child: child),
      ),
    );
  }
}

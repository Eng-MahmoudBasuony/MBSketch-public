/// Human-readable global time. Storage and seeking keep unrounded seconds.
String timelineTimeLabel(double seconds) {
  final centiseconds = (seconds * 100).round().clamp(0, 1 << 50);
  final minutes = centiseconds ~/ 6000;
  final rest = centiseconds % 6000;
  return '${minutes.toString().padLeft(2, '0')}:${(rest ~/ 100).toString().padLeft(2, '0')}.${(rest % 100).toString().padLeft(2, '0')}';
}

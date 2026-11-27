import 'package:flutter/material.dart';

/// Semantic timeline colors; document ink and exported artwork are independent.
abstract final class TimelineColors {
  static const narration = Color(0xff2b966b);
  static const narrationSurface = Color(0xff233d3a);
  static const pencil = Color(0xff605596);
  static const pencilSurface = Color(0xff36335c);
  static Color wave(ThemeData theme, {required bool music}) =>
      theme.brightness == Brightness.dark
      ? (music ? pencil : narration)
      : (music ? const Color(0xff70509f) : const Color(0xff16744f));
  static Color surface(ThemeData theme, {required bool music}) =>
      theme.brightness == Brightness.dark
      ? (music ? pencilSurface : narrationSurface)
      : wave(theme, music: music).withValues(alpha: .12);
}

import 'package:flutter/painting.dart';

/// Shared header-menu rules; unrelated canvas/timeline breakpoints stay local.
class HeaderMenuTokens {
  HeaderMenuTokens._();

  static const double compactBreakpoint = 600;
  static const double wordmarkWidth = 110;
  // The full reference header includes six menus and seven labelled commands.
  static const double editorExpandedBreakpoint = 1240;
  static bool usesCompactEditor(double width, double textScale) =>
      width / textScale < editorExpandedBreakpoint;
  static const double editorWordmarkWidth = 164;
  static const double editorExpandedHeight = 76;
  static const double editorCompactHeight = 48;
  static const double actionWidth = 56;
  static const double actionHeight = 58;
  static const double actionIconSize = 21;
  static const double actionLabelGap = 4;
  static const double actionLabelTracking = 0;
  static const double settingsActionWidth = 112;
  static const double groupGap = 12;
  static const double compactWordmarkWidth = 96;
  static const labelPadding = EdgeInsets.symmetric(horizontal: 8, vertical: 12);
}

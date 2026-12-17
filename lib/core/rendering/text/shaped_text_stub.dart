import 'dart:ui';

import '../../document/domain/project.dart';

Future<(Path, List<String>)?> shapeArabicText(
  Graphic graphic, {
  void Function(Path path, int color)? onColoredPath,
  void Function(int cluster, Path path, bool nonSpacing)? onGlyph,
  void Function(Rect bounds, int color, bool rtl)? onUnderline,
  void Function(Rect bounds)? onLayoutBounds,
}) async => null;

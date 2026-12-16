import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../document/domain/project.dart';
import 'language_fonts.dart';
import 'text_direction.dart';

/// Both shaping backends consume identical visual runs in UTF-16 offsets.
List<VisualSegment> visualSegments(
  Graphic g,
  String text,
  int offset,
  List<TextFormatRun> styles,
  bool hasColoredRuns,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: const TextStyle(fontFamily: 'Noto Sans Arabic', fontSize: 16),
    ),
    textDirection: graphicParagraphDirection(g, text),
  );
  try {
    painter.layout();
    final scripts = graphicFontPositions(g, text);
    final segments = <VisualSegment>[];
    for (var i = 0; i < text.length;) {
      final length =
          text.codeUnitAt(i) >= 0xd800 &&
              text.codeUnitAt(i) <= 0xdbff &&
              i + 1 < text.length
          ? 2
          : 1;
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + length),
      );
      final direction = boxes.isEmpty
          ? (segments.isEmpty
                ? graphicParagraphDirection(g, text)
                : segments.last.direction)
          : boxes.first.direction;
      final style = styles.firstWhere(
        (s) => offset + i >= s.start && offset + i < s.start + s.length,
      );
      if (segments.isNotEmpty &&
          segments.last.direction == direction &&
          (!g.languageFonts.enabled || segments.last.arabic == scripts[i]) &&
          (identical(segments.last.style, style) ||
              (hasColoredRuns &&
                  sameTextShapeStyle(segments.last.style, style)))) {
        segments.last.end = i + length;
        if (boxes.isNotEmpty) {
          segments.last.left = math.min(segments.last.left, boxes.first.left);
        }
      } else {
        segments.add(
          VisualSegment(
            i,
            i + length,
            direction,
            boxes.isEmpty
                ? (segments.isEmpty ? 0 : segments.last.left)
                : boxes.first.left,
            style,
            scripts[i],
          ),
        );
      }
      i += length;
    }
    segments.sort((a, b) => a.left.compareTo(b.left));
    return segments;
  } finally {
    painter.dispose();
  }
}

class VisualSegment {
  VisualSegment(
    this.start,
    this.end,
    this.direction,
    this.left,
    this.style,
    this.arabic,
  );
  final int start;
  int end;
  final TextDirection direction;
  double left;
  final TextFormatRun style;
  final bool arabic;
}

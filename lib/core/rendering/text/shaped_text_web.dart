@JS()
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../document/domain/project.dart';
import 'text_direction.dart';
import 'language_fonts.dart';

@JS('mbShapeText')
external JSPromise<JSString> _shapeText(
  JSString fontKey,
  JSUint8Array fontBytes,
  JSString text,
  JSString direction,
  int scale,
  int weight,
);

/// Web counterpart of the native HarfBuzz renderer. The bundled WASM returns
/// shaped glyph positions and vector outline commands from the same font bytes.
Future<(ui.Path, List<String>)?> shapeArabicText(
  Graphic g, {
  void Function(ui.Path path, int color)? onColoredPath,
  void Function(ui.Rect bounds)? onLayoutBounds,
}) async {
  if (!RegExp(r'[\u0600-\u08ff\ufb50-\ufdff\ufe70-\ufeff]')
          .hasMatch(g.text ?? '') &&
      g.font != 'Noto Sans Arabic' &&
      !g.languageFonts.enabled) {
    return null;
  }

  final Uint8List bytes = g.languageFonts.enabled || g.fontData == null
      ? (await rootBundle.load('assets/fonts/NotoSansArabic.ttf')).buffer
            .asUint8List()
      : base64Decode(g.fontData!);
  final fontKey = sha256.convert(bytes).toString();
  final warnings = <String>[
    if (!g.languageFonts.enabled &&
        g.fontData == null &&
        g.font != 'Noto Sans' &&
        g.font != 'Noto Sans Arabic')
      'The original font ${g.font} is unavailable; import its TTF/OTF file.',
  ];
  final output = ui.Path();
  final lines = <(TextDirection, double, List<(ui.Path, int)>)>[];
  final styles = resolveTextRuns(
    g.text ?? '',
    g.formatRuns,
    bold: g.bold,
    italic: g.italic,
    underline: g.underline,
    strike: g.strike,
  );
  final hasColoredRuns = g.formatRuns.any((run) => run.color != null);
  final ink = onColoredPath == null
      ? const <int>[]
      : textRunInk(g.text ?? '', styles, g.color);
  final languageFaces = <String, Uint8List>{};
  var offset = 0;
  var baseline = 0.0;

  try {
    for (final text in (g.text ?? '').split('\n')) {
      if (text.isEmpty) {
        offset++;
        baseline += g.fontSize * 1.6;
        continue;
      }
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontFamily: 'Noto Sans Arabic', fontSize: 16),
        ),
        textDirection: graphicParagraphDirection(g, text),
      )..layout();
      final scripts = graphicFontPositions(g, text);
      final segments = <_Segment>[];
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
          (item) =>
              offset + i >= item.start && offset + i < item.start + item.length,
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
            _Segment(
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
      painter.dispose();
      segments.sort((a, b) => a.left.compareTo(b.left));

      final logicalPaths = <(int, ui.Path, int)>[];
      var x = 0.0;
      for (final segment in segments) {
        final segmentText = text.substring(segment.start, segment.end);
        var selectedBytes = bytes;
        var selectedKey = fontKey;
        if (g.languageFonts.enabled) {
          final key = '${segment.arabic}:${segment.style.bold}';
          selectedBytes = languageFaces[key] ??= await languageFontBytes(
            g,
            segment.arabic,
            segment.style.bold,
          );
          selectedKey = sha256.convert(selectedBytes).toString();
        }
        final encoded = await _shapeText(
          selectedKey.toJS,
          selectedBytes.toJS,
          segmentText.toJS,
          (segment.direction == TextDirection.rtl ? 'rtl' : 'ltr').toJS,
          (g.fontSize * 64).round(),
          segment.style.bold ? 700 : 400,
        ).toDart;
        final decoded = jsonDecode(encoded.toDart) as Map<String, dynamic>;
        final startX = x;
        for (final raw in decoded['glyphs'] as List<dynamic>) {
          final glyph = raw as Map<String, dynamic>;
          if (glyph['glyphId'] == 0 &&
              !warnings.contains(
                'The selected font is missing characters. Choose an Arabic font.',
              )) {
            warnings.add(
              'The selected font is missing characters. Choose an Arabic font.',
            );
          }
          final target = _pathFromCommands(glyph['commands'] as List<dynamic>);
          final matrix = Matrix4.identity();
          if (segment.style.italic) matrix.setEntry(0, 1, -.2);
          final path = target
              .transform(matrix.storage)
              .shift(
                ui.Offset(
                  x + (glyph['xOffset'] as num).toDouble() / 64,
                  baseline - (glyph['yOffset'] as num).toDouble() / 64,
                ),
              );
          logicalPaths.add((
            offset + segment.start + (glyph['cluster'] as num).toInt(),
            path,
            ink.isEmpty
                ? g.color
                : ink[offset +
                      segment.start +
                      (glyph['cluster'] as num).toInt()],
          ));
          x += (glyph['xAdvance'] as num).toDouble() / 64;
        }
        final decoration = ui.Path();
        if (segment.style.underline) {
          decoration.addRect(
            ui.Rect.fromLTWH(
              startX,
              baseline + g.fontSize * .12,
              x - startX,
              math.max(1, g.fontSize / 18),
            ),
          );
        }
        if (segment.style.strike) {
          decoration.addRect(
            ui.Rect.fromLTWH(
              startX,
              baseline - g.fontSize * .3,
              x - startX,
              math.max(1, g.fontSize / 18),
            ),
          );
        }
        logicalPaths.add((
          offset + segment.end,
          decoration,
          segment.style.color ?? g.color,
        ));
      }

      final ordered = logicalPaths.indexed.toList()
        ..sort((a, b) {
          final order = a.$2.$1.compareTo(b.$2.$1);
          return order == 0 ? a.$1.compareTo(b.$1) : order;
        });
      lines.add((
        graphicParagraphDirection(g, text),
        x,
        ordered.map((item) => (item.$2.$2, item.$2.$3)).toList(),
      ));
      offset += text.length + 1;
      baseline += g.fontSize * 1.6;
    }
  } catch (error) {
    throw FormatException('Web HarfBuzz shaping failed: $error');
  }

  final width = lines.fold(0.0, (value, line) => math.max(value, line.$2));
  for (final line in lines) {
    final shift = ui.Offset(
      line.$1 == TextDirection.rtl ? width - line.$2 : 0,
      0,
    );
    for (final path in line.$3) {
      output.addPath(path.$1, shift);
      onColoredPath?.call(path.$1.shift(shift), path.$2);
    }
  }
  onLayoutBounds?.call(
    ui.Rect.fromLTWH(
      0,
      -g.fontSize * 1.2,
      width,
      (g.text ?? '').split('\n').length * g.fontSize * 1.6,
    ),
  );
  return (output, warnings);
}

ui.Path _pathFromCommands(List<dynamic> commands) {
  final path = ui.Path();
  for (final raw in commands) {
    final command = raw as Map<String, dynamic>;
    final values = (command['values'] as List<dynamic>)
        .map((value) => (value as num).toDouble() / 64)
        .toList();
    switch (command['type']) {
      case 'M':
        path.moveTo(values[0], -values[1]);
      case 'L':
        path.lineTo(values[0], -values[1]);
      case 'Q':
        path.quadraticBezierTo(values[0], -values[1], values[2], -values[3]);
      case 'C':
        path.cubicTo(
          values[0],
          -values[1],
          values[2],
          -values[3],
          values[4],
          -values[5],
        );
      case 'Z':
        path.close();
    }
  }
  return path;
}

class _Segment {
  _Segment(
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

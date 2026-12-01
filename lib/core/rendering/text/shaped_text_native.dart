import 'dart:convert';
import 'dart:ffi';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:harfbuzz_ffi/harfbuzz_ffi_bindings.dart' as hb;

import '../../document/domain/project.dart';
import 'text_direction.dart';
import 'language_fonts.dart';

/// Native shaping and outlines share the exact font bytes. Flutter's paragraph
/// engine resolves visual bidi runs; HarfBuzz supplies GSUB/GPOS and paths.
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
  final bytes = g.languageFonts.enabled || g.fontData == null
      ? (await rootBundle.load('assets/fonts/NotoSansArabic.ttf')).buffer
            .asUint8List()
      : base64Decode(g.fontData!);
  final memory = calloc<Uint8>(bytes.length)
    ..asTypedList(bytes.length).setAll(0, bytes);
  final blob = hb.hb_blob_create(
    memory.cast(),
    bytes.length,
    hb.hb_memory_mode_t.HB_MEMORY_MODE_DUPLICATE,
    nullptr,
    nullptr,
  );
  calloc.free(memory);
  final face = hb.hb_face_create(blob, 0);
  if (hb.hb_face_get_glyph_count(face) == 0) {
    hb.hb_face_destroy(face);
    hb.hb_blob_destroy(blob);
    throw const FormatException('Invalid font data');
  }
  final font = hb.hb_font_create(face);
  hb.hb_ot_font_set_funcs(font);
  final scale = (g.fontSize * 64).round();
  hb.hb_font_set_scale(font, scale, scale);
  final drawer = hb.hb_draw_funcs_create();
  var target = ui.Path();
  final move = NativeCallable<hb.hb_draw_move_to_func_tFunction>.isolateLocal(
    (
      Pointer<hb.hb_draw_funcs_t> a,
      Pointer<Void> b,
      Pointer<hb.hb_draw_state_t> c,
      double x,
      double y,
      Pointer<Void> d,
    ) => target.moveTo(x / 64, -y / 64),
  );
  final line = NativeCallable<hb.hb_draw_line_to_func_tFunction>.isolateLocal(
    (
      Pointer<hb.hb_draw_funcs_t> a,
      Pointer<Void> b,
      Pointer<hb.hb_draw_state_t> c,
      double x,
      double y,
      Pointer<Void> d,
    ) => target.lineTo(x / 64, -y / 64),
  );
  final quad =
      NativeCallable<hb.hb_draw_quadratic_to_func_tFunction>.isolateLocal(
        (
          Pointer<hb.hb_draw_funcs_t> a,
          Pointer<Void> b,
          Pointer<hb.hb_draw_state_t> c,
          double x1,
          double y1,
          double x,
          double y,
          Pointer<Void> d,
        ) => target.quadraticBezierTo(x1 / 64, -y1 / 64, x / 64, -y / 64),
      );
  final cubic = NativeCallable<hb.hb_draw_cubic_to_func_tFunction>.isolateLocal(
    (
      Pointer<hb.hb_draw_funcs_t> a,
      Pointer<Void> b,
      Pointer<hb.hb_draw_state_t> c,
      double x1,
      double y1,
      double x2,
      double y2,
      double x,
      double y,
      Pointer<Void> d,
    ) => target.cubicTo(x1 / 64, -y1 / 64, x2 / 64, -y2 / 64, x / 64, -y / 64),
  );
  final close =
      NativeCallable<hb.hb_draw_close_path_func_tFunction>.isolateLocal(
        (
          Pointer<hb.hb_draw_funcs_t> a,
          Pointer<Void> b,
          Pointer<hb.hb_draw_state_t> c,
          Pointer<Void> d,
        ) => target.close(),
      );
  hb.hb_draw_funcs_set_move_to_func(
    drawer,
    move.nativeFunction,
    nullptr,
    nullptr,
  );
  hb.hb_draw_funcs_set_line_to_func(
    drawer,
    line.nativeFunction,
    nullptr,
    nullptr,
  );
  hb.hb_draw_funcs_set_quadratic_to_func(
    drawer,
    quad.nativeFunction,
    nullptr,
    nullptr,
  );
  hb.hb_draw_funcs_set_cubic_to_func(
    drawer,
    cubic.nativeFunction,
    nullptr,
    nullptr,
  );
  hb.hb_draw_funcs_set_close_path_func(
    drawer,
    close.nativeFunction,
    nullptr,
    nullptr,
  );
  final output = ui.Path();
  final lines = <(TextDirection, double, List<(ui.Path, int)>)>[];
  final warnings = <String>[
    if (!g.languageFonts.enabled &&
        g.fontData == null &&
        g.font != 'Noto Sans' &&
        g.font != 'Noto Sans Arabic')
      'The original font ${g.font} is unavailable; import its TTF/OTF file.',
  ];
  var offset = 0, baseline = 0.0;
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
  final languageFaces = <String, _LanguageFace>{};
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
      final input = calloc<Uint16>(text.length)
        ..asTypedList(text.length).setAll(0, text.codeUnits);
      var x = 0.0;
      try {
        for (final segment in segments) {
          var selectedFont = font;
          if (g.languageFonts.enabled) {
            final key = '${segment.arabic}:${segment.style.bold}';
            if (!languageFaces.containsKey(key)) {
              languageFaces[key] = _LanguageFace(
                await languageFontBytes(g, segment.arabic, segment.style.bold),
                scale,
              );
            }
            selectedFont = languageFaces[key]!.font;
          }
          final variation = calloc<hb.hb_variation_t>();
          variation.ref
            ..tag = 0x77676874
            ..value = segment.style.bold ? 700 : 400;
          hb.hb_font_set_variations(selectedFont, variation, 1);
          calloc.free(variation);
          final buffer = hb.hb_buffer_create();
          try {
            hb.hb_buffer_add_utf16(
              buffer,
              input,
              text.length,
              segment.start,
              segment.end - segment.start,
            );
            hb.hb_buffer_set_direction(
              buffer,
              segment.direction == TextDirection.rtl
                  ? hb.hb_direction_t.HB_DIRECTION_RTL
                  : hb.hb_direction_t.HB_DIRECTION_LTR,
            );
            hb.hb_buffer_guess_segment_properties(buffer);
            hb.hb_shape(selectedFont, buffer, nullptr, 0);
            final count = hb.hb_buffer_get_length(buffer);
            final infos = hb.hb_buffer_get_glyph_infos(buffer, nullptr);
            final positions = hb.hb_buffer_get_glyph_positions(buffer, nullptr);
            final startX = x;
            for (var i = 0; i < count; i++) {
              final info = infos[i], position = positions[i];
              if (info.codepoint == 0 &&
                  !warnings.contains(
                    'The selected font is missing characters. Choose an Arabic font.',
                  )) {
                warnings.add(
                  'The selected font is missing characters. Choose an Arabic font.',
                );
              }
              target = ui.Path();
              hb.hb_font_draw_glyph(
                selectedFont,
                info.codepoint,
                drawer,
                nullptr,
              );
              final matrix = Matrix4.identity();
              if (segment.style.italic) matrix.setEntry(0, 1, -.2);
              final path = target
                  .transform(matrix.storage)
                  .shift(
                    ui.Offset(
                      x + position.x_offset / 64,
                      baseline - position.y_offset / 64,
                    ),
                  );
              logicalPaths.add((
                offset + info.cluster,
                path,
                ink.isEmpty ? g.color : ink[offset + info.cluster],
              ));
              x += position.x_advance / 64;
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
          } finally {
            hb.hb_buffer_destroy(buffer);
          }
        }
      } finally {
        calloc.free(input);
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
  } finally {
    for (final face in languageFaces.values) {
      face.dispose();
    }
    hb.hb_draw_funcs_destroy(drawer);
    move.close();
    line.close();
    quad.close();
    cubic.close();
    close.close();
    hb.hb_font_destroy(font);
    hb.hb_face_destroy(face);
    hb.hb_blob_destroy(blob);
  }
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

class _LanguageFace {
  _LanguageFace(Uint8List bytes, int scale) {
    final memory = calloc<Uint8>(bytes.length)
      ..asTypedList(bytes.length).setAll(0, bytes);
    blob = hb.hb_blob_create(
      memory.cast(),
      bytes.length,
      hb.hb_memory_mode_t.HB_MEMORY_MODE_DUPLICATE,
      nullptr,
      nullptr,
    );
    calloc.free(memory);
    face = hb.hb_face_create(blob, 0);
    if (hb.hb_face_get_glyph_count(face) == 0) {
      hb.hb_face_destroy(face);
      hb.hb_blob_destroy(blob);
      throw const FormatException('Invalid font data');
    }
    font = hb.hb_font_create(face);
    hb.hb_ot_font_set_funcs(font);
    hb.hb_font_set_scale(font, scale, scale);
  }
  late final Pointer<hb.hb_blob_t> blob;
  late final Pointer<hb.hb_face_t> face;
  late final Pointer<hb.hb_font_t> font;
  void dispose() {
    hb.hb_font_destroy(font);
    hb.hb_face_destroy(face);
    hb.hb_blob_destroy(blob);
  }
}

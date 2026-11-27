import 'dart:io';
import 'dart:convert';

import 'package:glyph_path/glyph_path.dart';

void main() {
  final font = Font.parse(
    File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
  );
  stdout.writeln(font.generateGlyphPaths('Flutter',fontSize:48).toSvgPathData());
  for (final kerning in [true, false]) {
    final r = font.generateGlyphPaths(
      'Flutter',
      fontSize: 48,
      kerning: kerning,
    );
    stdout.writeln(
      jsonEncode({
        'kerning': kerning,
        'glyphs': [
          for (final g in r.glyphs)
            {'text': g.sourceText, 'x': g.positionX, 'advance': g.advanceWidth},
        ],
      }),
    );
  }
}

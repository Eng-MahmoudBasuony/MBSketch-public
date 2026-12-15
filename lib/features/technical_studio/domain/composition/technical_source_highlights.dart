part of 'technical_board_composer.dart';

extension _TechnicalSourceHighlights on _BoardBuilder {
  Future<Rect> sourceRangeRect(Graphic source, int start, int length) async {
    final value = source.text!;
    if (start < 0 || length <= 0 || start + length > value.length) {
      throw const FormatException('Invalid source annotation');
    }
    final quote = value.substring(start, start + length);
    final lineStart = start == 0 ? 0 : value.lastIndexOf('\n', start - 1) + 1;
    final row = value.substring(0, start).split('\n').length - 1;
    final prefix = value.substring(lineStart, start);
    Future<double> advance(String part) async {
      if (part.isEmpty) return 0;
      final glyph = await art.load(
        textGraphic(
          part,
          code: CodeText(part, CodeLanguage.plain),
          languages: source.languageFonts,
        ),
      );
      return glyph.size.width;
    }

    final intrinsic = await art.load(source),
        scale = source.width / intrinsic.size.width;
    final left = await advance(prefix), right = await advance('$prefix$quote');
    final rowHeight = source.height / value.split('\n').length;
    return Rect.fromLTWH(
      source.x + left * scale,
      source.y + row * rowHeight,
      (right - left) * scale,
      rowHeight,
    );
  }

  Future<Rect> sourceQuoteRect(Graphic source, String quote) =>
      sourceRangeRect(source, source.text!.indexOf(quote), quote.length);

  Future<Rect> sourceLineRect(Graphic source, String quote) {
    final value = source.text!, offset = value.indexOf(quote);
    final start = offset == 0 ? 0 : value.lastIndexOf('\n', offset - 1) + 1;
    final newline = value.indexOf('\n', offset);
    final end = newline < 0 ? value.length : newline;
    return sourceRangeRect(source, start, end - start);
  }

  Future<List<Rect>> sourceLines(Graphic source) async {
    final result = <Rect>[], lines = source.text!.split('\n');
    final intrinsic = await art.load(source),
        scale = source.width / intrinsic.size.width;
    for (final entry in lines.indexed) {
      if (entry.$2.trim().isEmpty) continue;
      final lineArt = await art.load(
        textGraphic(
          entry.$2,
          code: CodeText(entry.$2, CodeLanguage.plain),
          languages: source.languageFonts,
        ),
      );
      result.add(
        Rect.fromLTWH(
          source.x,
          source.y + source.height / lines.length * entry.$1,
          lineArt.size.width * scale,
          source.height / lines.length,
        ),
      );
    }
    return result;
  }

  void sourceHighlight(
    Graphic source,
    Rect region,
    int ink, {
    required String group,
    bool wholeLine = false,
  }) {
    final target = wholeLine
        ? Rect.fromLTWH(
            source.x - 3,
            region.top,
            source.width + 6,
            region.height,
          )
        : region.inflate(3);
    // A teaching mark belongs to its explanatory phrase, after the source has
    // been drawn once. A translucent overlay preserves editable source ink;
    // an opaque background placed before source would appear prematurely.
    final local = target.deflate(1);
    graphics.add(
      Graphic(
        name: t('Source emphasis', 'تمييز الكود'),
        groupId: group,
        x: local.left,
        y: local.top,
        width: local.width,
        height: local.height,
        duration: .3,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${local.width}" height="${local.height}">'
            '<rect x="1" y="1" width="${local.width - 2}" height="${local.height - 2}" rx="4" '
            'fill="${_hex(ink)}" fill-opacity="0.12" stroke="${_hex(ink)}" stroke-opacity="0.4" stroke-width="1.4"/></svg>',
      ),
    );
  }
}

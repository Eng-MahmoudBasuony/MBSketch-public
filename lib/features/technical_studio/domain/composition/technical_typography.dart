part of 'technical_board_composer.dart';

extension _TechnicalTypography on _BoardBuilder {
  Graphic textGraphic(
    String value, {
    double size = 28,
    int color = technicalInk,
    bool title = false,
    CodeText? code,
    List<TextFormatRun> emphasis = const [],
    String? group,
    bool bold = false,
    TextLanguageFonts? languages,
  }) {
    // An English board may still contain an Arabic explanation. Never force
    // that text through the embedded Latin handwriting font.
    final handwriting =
        title && !arabic && !arabicFontPositions(value).contains(true);
    return Graphic(
      text: value,
      name: value,
      color: color,
      groupId: group,
      font: code != null
          ? 'JetBrains Mono'
          : handwriting
          ? 'Kalam'
          : 'Noto Sans',
      fontData: code != null
          ? fonts.$1
          : handwriting
          ? fonts.$2
          : null,
      fontSize: size,
      languageFonts:
          languages ??
          (code != null && arabicFontPositions(value).contains(true)
              ? TextLanguageFonts(
                  enabled: true,
                  english: TextFontFace(name: 'JetBrains Mono', data: fonts.$1),
                )
              : const TextLanguageFonts()),
      bold: bold,
      sourceJson: code?.metadata ?? const {},
      formatRuns: [...?code?.runs, ...emphasis],
      duration: math.min(2.0, math.max(.35, value.runes.length * .025)),
    );
  }

  Future<Graphic> text(
    String value,
    Rect rect, {
    double size = 28,
    int color = technicalInk,
    bool title = false,
    bool centered = false,
    CodeText? code,
    List<TextFormatRun> emphasis = const [],
    String? group,
    bool bold = false,
    TextLanguageFonts? languages,
    double minimumCodePixels = technicalCodePixelsAt480,
  }) async {
    if (!active()) throw const FormatException('stale_project');
    var graphic = textGraphic(
      value,
      size: size,
      color: color,
      title: title,
      code: code,
      emphasis: emphasis,
      group: group,
      bold: bold,
      languages: languages,
    );
    final artwork = await art.load(graphic);
    if (!active()) throw const FormatException('stale_project');
    final fit = checkedTextScale(
      graphic,
      artwork,
      rect.size,
      minimumCodePixels: code == null ? null : minimumCodePixels,
    );
    graphic = graphic.copyWith(
      x:
          rect.left +
          (centered ? (rect.width - artwork.size.width * fit) / 2 : 0),
      y: rect.top,
      width: artwork.size.width * fit,
      height: artwork.size.height * fit,
    );
    graphics.add(graphic);
    return graphic;
  }

  double checkedTextScale(
    Graphic graphic,
    Artwork artwork,
    Size available, {
    double? minimumCodePixels,
  }) {
    if (artwork.warnings.isNotEmpty || artwork.size.isEmpty) {
      throw TechnicalFontFailure(graphic.text!, artwork.warnings);
    }
    final fit = math.min(
      1.0,
      math.min(
        available.width / artwork.size.width,
        available.height / artwork.size.height,
      ),
    );
    if ((minimumCodePixels != null &&
            graphic.fontSize * fit / 2 < minimumCodePixels - .01) ||
        (minimumCodePixels == null &&
            graphic.fontSize * fit < technicalMinimumLabelSourceSize)) {
      throw TechnicalLayoutFailure(graphic.text!, available, artwork.size);
    }
    return fit;
  }

  Future<Graphic> codeBlock(
    CodeText code,
    Rect rect,
    String group, {
    bool numbers = true,
    List<TextFormatRun> emphasis = const [],
    double minimumCodePixels = technicalCodePixelsAt480,
  }) async {
    final lines = code.source.split('\n').length;
    final gutter = numbers ? 42.0 : 0.0;
    final graphic = await text(
      code.source,
      Rect.fromLTWH(
        rect.left + gutter,
        rect.top,
        rect.width - gutter,
        rect.height,
      ),
      size: technicalCodePixelsAt480 * 2,
      code: code,
      emphasis: emphasis,
      group: group,
      minimumCodePixels: minimumCodePixels,
    );
    if (numbers) {
      // The shared single-pen scheduler gives the final member of a phrase
      // group the remaining drawing window. Keep source after its supporting
      // line numbers so decorative context cannot consume the code's pen time.
      graphics.remove(graphic);
      final labels = [for (var i = 1; i <= lines; i++) '$i'].join('\n');
      await text(
        labels,
        Rect.fromLTWH(rect.left, rect.top, gutter - 10, rect.height),
        size: 28,
        code: CodeText(labels, CodeLanguage.plain),
        color: 0xff82908f,
        languages: graphic.languageFonts,
        group: group,
        minimumCodePixels: minimumCodePixels,
      );
      final numbersGraphic = graphics.removeLast();
      graphics.add(
        numbersGraphic.copyWith(
          width: numbersGraphic.width * graphic.height / numbersGraphic.height,
          height: graphic.height,
        ),
      );
      graphics.add(graphic);
    }
    return graphic;
  }

  Future<String> wrappedLabel(String value, Size available, double size) async {
    final lines = <String>[];
    var line = '';
    for (final word in value.split(RegExp(r'\s+'))) {
      final candidate = line.isEmpty ? word : '$line $word';
      // Labels are rendered as titles below; wrap using that exact font/style,
      // not a different font whose advances may choose incompatible breaks.
      final measured = await art.load(
        textGraphic(candidate, size: size, title: true),
      );
      if (!active()) throw const FormatException('stale_project');
      if (measured.warnings.isNotEmpty) {
        throw TechnicalFontFailure(value, measured.warnings);
      }
      if (line.isNotEmpty && measured.size.width > available.width) {
        lines.add(line);
        line = word;
      } else {
        line = candidate;
      }
    }
    if (line.isNotEmpty) lines.add(line);
    final wrapped = lines.join('\n');
    final graphic = textGraphic(wrapped, size: size, title: true);
    final measured = await art.load(graphic);
    if (!active()) throw const FormatException('stale_project');
    if (lines.length > 2) {
      throw TechnicalLayoutFailure(value, available, measured.size);
    }
    checkedTextScale(graphic, measured, available);
    return wrapped;
  }
}

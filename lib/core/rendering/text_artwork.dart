part of 'artwork.dart';

Future<Artwork> _buildTextArtwork(
  Graphic g,
  Map<String, glyph.Font> fonts,
) async {
  final codeLayout = hasCodeTextLayout(g.sourceJson);
  if (codeLayout) {
    final display = codeDisplayText(g.text ?? '', g.formatRuns);
    g = g.copyWith(text: display.$1, formatRuns: display.$2);
  }
  final guide = codeLayout ? null : writingGuide(g);
  var writing = guide == latinGuide;
  final embedded = g.fontData?.isNotEmpty ?? false;
  final split = g.languageFonts;
  final text = g.text ?? '';
  late final resolved = resolveTextRuns(
    text,
    g.formatRuns,
    bold: g.bold,
    italic: g.italic,
    underline: g.underline,
    strike: g.strike,
  );
  final letters = <(String, ui.Path, TextFormatRun)>[];
  final underlines = <WritingLine>[];
  TextFormatRun styleAt(int index) => resolved.firstWhere(
    (s) => index >= s.start && index < s.start + s.length,
  );
  final colored = g.formatRuns.any((r) => r.color != null);
  final shapedLetters =
      <({int cluster, ui.Path path, bool mark, TextFormatRun style})>[];
  final coloredPaths = <(ui.Path, int)>[];
  ui.Rect? layoutBounds;
  final shaped = await shapeArabicText(
    g,
    onGlyph: guide == null
        ? null
        : (cluster, path, mark) => shapedLetters.add((
            cluster: cluster,
            path: path,
            mark: mark,
            style: styleAt(cluster),
          )),
    onUnderline: guide == null
        ? null
        : (bounds, color, rtl) =>
              underlines.add((bounds: bounds, color: color, rtl: rtl)),
    onColoredPath: colored
        ? (path, color) => coloredPaths.add((path, color))
        : null,
    onLayoutBounds: codeLayout ? (bounds) => layoutBounds = bounds : null,
  );
  if (shaped != null) {
    final bounds = codeLayout && layoutBounds != null
        ? shaped.$1.getBounds().expandToInclude(layoutBounds!)
        : shaped.$1.getBounds();
    final path = shaped.$1.shift(-bounds.topLeft);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    if (colored) {
      for (final entry in coloredPaths) {
        canvas.drawPath(
          entry.$1.shift(-bounds.topLeft),
          ui.Paint()..color = ui.Color(entry.$2),
        );
      }
    } else {
      canvas.drawPath(path, ui.Paint()..color = ui.Color(g.color));
    }
    return Artwork(
      recorder.endRecording(),
      ui.Size(math.max(1, bounds.width), math.max(1, bounds.height)),
      [path],
      shaped.$2,
      letterHeight: guide == null
          ? null
          : _letterHeight(
              shapedLetters
                  .where((item) => !item.mark)
                  .map((item) => item.path),
              g.fontSize,
            ),
      writing: guide != null && shaped.$2.isEmpty
          ? arabicMotion(
              shapedLetters,
              g.text!,
              bounds.topLeft,
              g.fontSize,
              underlines,
              embeddedLatin: split.enabled
                  ? split.english.data.isNotEmpty
                  : embedded,
              embeddedArabic: split.enabled
                  ? split.arabic.data.isNotEmpty
                  : embedded,
            )
          : null,
      strokeColors: colored
          ? [
              for (final entry in coloredPaths)
                for (final _ in entry.$1.computeMetrics()) entry.$2,
            ]
          : null,
    );
  }
  Future<glyph.Font> fontFor(bool bold, String? data) async {
    final key = data ?? (bold ? 'bold' : 'regular');
    if (!fonts.containsKey(key)) {
      final bytes = data != null
          ? base64Decode(data)
          : (await rootBundle.load(
              'assets/fonts/NotoSans-${bold ? 'Bold' : 'Regular'}.ttf',
            )).buffer.asUint8List();
      fonts[key] = glyph.Font.parse(bytes);
    }
    return fonts[key]!;
  }

  final runs = colored ? mergeTextShapeRuns(resolved) : resolved;
  final ink = colored ? textRunInk(text, resolved, g.color) : const <int>[];
  final path = ui.Path();
  final animation = ui.Path();
  final animationLengths = <double>[];
  final animationColors = <int>[];
  var missingCodeGlyph = false;
  double x = 0, y = 0, maxAdvance = 0, ascent = 0, lineHeight = 0;
  for (final run in runs) {
    var sourceOffset = run.start;
    final face = g.variantFor(run);
    final font = await fontFor(
      run.bold,
      face != null && face.data.isNotEmpty ? face.data : g.fontData,
    );
    if (codeLayout) {
      ascent = math.max(ascent, font.ascender / font.unitsPerEm * g.fontSize);
      lineHeight = math.max(
        lineHeight,
        (font.ascender - font.descender + font.lineGap) /
            font.unitsPerEm *
            g.fontSize,
      );
    }
    final lines = text.substring(run.start, run.start + run.length).split('\n');
    for (var i = 0; i < lines.length; i++) {
      if ((codeLayout || writing) &&
          font
              .resolveGlyphIdsForLayout(lines[i].replaceAll('\r', ''))
              .any((g) => g.glyphId == 0)) {
        missingCodeGlyph = codeLayout;
        writing = false;
      }
      final result = font.generateGlyphPaths(
        lines[i].replaceAll('\r', ''),
        fontSize: g.fontSize,
      );
      final transform = Matrix4.identity()
        ..translateByDouble(x, y, 0, 1)
        ..scaleByDouble(1, -1, 1, 1);
      if (run.italic && face?.italic != true) transform.setEntry(0, 1, .2);
      final runPath = result.toUiPath().transform(transform.storage);
      final data = wpfTextPathData(result);
      final flattened = svgFlattenedPath(data, transform);
      animation.addPath(
        flattened?.$1 ?? result.toUiPath().transform(transform.storage),
        ui.Offset.zero,
      );
      animationLengths.addAll(
        flattened?.$2 ?? svgStrokeLengths(data, transform),
      );
      if (colored || writing) {
        var glyphOffset = 0;
        for (final item in result.glyphs) {
          final glyphResult = glyph.TextPathResult(
            glyphs: [item],
            unitsPerEm: result.unitsPerEm,
            ascender: font.ascender.toDouble(),
            descender: font.descender.toDouble(),
            scale: result.scale,
          );
          final glyphPath = glyphResult.toUiPath().transform(transform.storage);
          final sourceIndex = lines[i].indexOf(item.sourceText, glyphOffset);
          final offset = sourceOffset + math.max<int>(0, sourceIndex);
          glyphOffset = math.max(0, sourceIndex) + item.sourceText.length;
          if (writing) {
            letters.add((
              item.sourceText,
              glyphPath,
              colored ? styleAt(offset) : run,
            ));
          }
          if (!colored) continue;
          final color = ink[offset];
          coloredPaths.add((glyphPath, color));
          final glyphAnimation =
              svgFlattenedPath(wpfTextPathData(glyphResult), transform)?.$1 ??
              glyphPath;
          animationColors.addAll([
            for (final _ in glyphAnimation.computeMetrics()) color,
          ]);
        }
      }
      final advance = result.glyphs.isEmpty
          ? 0.0
          : result.glyphs.last.positionX + result.glyphs.last.advanceWidth;
      final thickness = math.max(1.0, g.fontSize / 18);
      final decorations = ui.Path();
      if (run.underline) {
        decorations.addRect(
          ui.Rect.fromLTWH(x, y + g.fontSize * .12, advance, thickness),
        );
      }
      if (writing && run.underline) {
        underlines.add((
          bounds: decorations.getBounds(),
          color: run.color ?? g.color,
          rtl: false,
        ));
      }
      if (run.strike) {
        decorations.addRect(
          ui.Rect.fromLTWH(x, y - g.fontSize * .3, advance, thickness),
        );
      }
      runPath.addPath(decorations, ui.Offset.zero);
      path.addPath(runPath, ui.Offset.zero);
      if (colored) coloredPaths.add((decorations, run.color ?? g.color));
      sourceOffset += lines[i].length + 1;
      x += advance;
      if (codeLayout) maxAdvance = math.max(maxAdvance, x);
      if (i + 1 < lines.length) {
        x = 0;
        y +=
            (font.ascender - font.descender + font.lineGap) /
            font.unitsPerEm *
            g.fontSize;
      }
    }
  }
  var bounds = path.getBounds();
  if (bounds.isEmpty) bounds = ui.Rect.fromLTWH(0, 0, g.fontSize, g.fontSize);
  if (codeLayout) {
    bounds = bounds.expandToInclude(
      ui.Rect.fromLTWH(0, -ascent, maxAdvance, y + lineHeight),
    );
  }
  final origin = bounds.topLeft;
  final normalized = path.shift(-origin);
  if (!codeLayout) bounds = normalized.getBounds();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (colored) {
    for (final entry in coloredPaths) {
      canvas.drawPath(
        entry.$1.shift(-origin),
        ui.Paint()..color = ui.Color(entry.$2),
      );
    }
  } else {
    canvas.drawPath(normalized, ui.Paint()..color = ui.Color(g.color));
  }
  final warnings = <String>[];
  if (missingCodeGlyph) {
    warnings.add('The selected code font does not cover every character.');
  }
  if (RegExp(r'[\u0600-\u08ff\u0900-\u0dff]').hasMatch(g.text ?? '')) {
    warnings.add(
      'Complex-script shaping is not yet equivalent to WPF. Import outlined SVG for reference geometry.',
    );
  }
  if (g.fontData == null && g.font != 'Noto Sans') {
    warnings.add(
      'The original font ${g.font} is unavailable; import its TTF/OTF file.',
    );
  }
  final hasDecorations = runs.any((r) => r.underline || r.strike);
  return Artwork(
    recorder.endRecording(),
    ui.Size(math.max(1, bounds.width), math.max(1, bounds.height)),
    [hasDecorations ? normalized : animation.shift(-origin)],
    warnings,
    letterHeight: writing
        ? _letterHeight(letters.map((item) => item.$2), g.fontSize)
        : null,
    writing: writing
        ? letterMotion(
            letters,
            origin,
            g.fontSize,
            underlines,
            embedded: embedded,
          )
        : null,
    strokeLengths: hasDecorations ? null : animationLengths,
    strokeColors: !colored
        ? null
        : hasDecorations
        ? [
            for (final entry in coloredPaths)
              for (final _ in entry.$1.computeMetrics()) entry.$2,
          ]
        : animationColors,
  );
}

// Use the upper middle of the distribution: isolated dots and punctuation
// should not enlarge the line, nor should one tall ascender shrink it.
double? _letterHeight(Iterable<ui.Path> glyphs, double em) {
  final heights =
      glyphs
          .map((p) => p.getBounds().height)
          .where((h) => h.isFinite && h > em * .24)
          .toList()
        ..sort();
  return heights.isEmpty ? null : heights[((heights.length - 1) * .65).round()];
}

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
  final colored = g.formatRuns.any((r) => r.color != null);
  final coloredPaths = <(ui.Path, int)>[];
  ui.Rect? layoutBounds;
  final shaped = await shapeArabicText(
    g,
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
      strokeColors: colored
          ? [
              for (final entry in coloredPaths)
                for (final _ in entry.$1.computeMetrics()) entry.$2,
            ]
          : null,
    );
  }
  Future<glyph.Font> fontFor(bool bold) async {
    final key = g.fontData ?? (bold ? 'bold' : 'regular');
    if (!fonts.containsKey(key)) {
      final bytes = g.fontData != null
          ? base64Decode(g.fontData!)
          : (await rootBundle.load(
              'assets/fonts/NotoSans-${bold ? 'Bold' : 'Regular'}.ttf',
            )).buffer.asUint8List();
      fonts[key] = glyph.Font.parse(bytes);
    }
    return fonts[key]!;
  }

  final text = g.text ?? '';
  final resolved = resolveTextRuns(
    text,
    g.formatRuns,
    bold: g.bold,
    italic: g.italic,
    underline: g.underline,
    strike: g.strike,
  );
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
    final font = await fontFor(run.bold);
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
      if (codeLayout &&
          font
              .resolveGlyphIdsForLayout(lines[i].replaceAll('\r', ''))
              .any((g) => g.glyphId == 0)) {
        missingCodeGlyph = true;
      }
      final result = font.generateGlyphPaths(
        lines[i].replaceAll('\r', ''),
        fontSize: g.fontSize,
      );
      final transform = Matrix4.identity()
        ..translateByDouble(x, y, 0, 1)
        ..scaleByDouble(1, -1, 1, 1);
      if (run.italic) transform.setEntry(0, 1, .2);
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
      if (colored) {
        var glyphOffset = 0;
        for (final item in result.glyphs) {
          final sourceIndex = lines[i].indexOf(item.sourceText, glyphOffset);
          final color = ink[sourceOffset + math.max(0, sourceIndex)];
          glyphOffset = math.max(0, sourceIndex) + item.sourceText.length;
          final glyphResult = glyph.TextPathResult(
            glyphs: [item],
            unitsPerEm: result.unitsPerEm,
            ascender: font.ascender.toDouble(),
            descender: font.descender.toDouble(),
            scale: result.scale,
          );
          final glyphPath = glyphResult.toUiPath().transform(transform.storage);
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

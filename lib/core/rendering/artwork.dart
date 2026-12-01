import 'paint_reveal.dart';

import 'package:flutter/foundation.dart' show compute;

import '../document/domain/drawing_hands.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:xml/xml.dart';
import 'package:crypto/crypto.dart';
import 'package:glyph_path/glyph_path.dart' as glyph;
import 'package:glyph_path_flutter/glyph_path_flutter.dart';

import '../document/domain/project.dart';
import '../document/domain/raster_artwork.dart';
import '../document/domain/image_element.dart';
import '../document/domain/code_text.dart';
import 'svg_contours.dart';
import 'svg_wpf_joins.dart';
import 'svg_flattened_path.dart';
import 'svg_stroke_lengths.dart';
import 'svg_paint.dart';
import 'local_trace_svg.dart';
import 'text/shaped_text.dart';
import 'text/wpf_text_contours.dart';
export 'svg_contours.dart';

class Artwork {
  Artwork(
    this.picture,
    this.size,
    List<ui.Path> paths,
    this.warnings, {
    this.isRaster = false,
    this.revealPaint = false,
    this.contourReveal,
    this.sourcePixelPaint = false,
    this.preview,
    List<double>? strokeLengths,
    List<ui.Path?>? strokeClips,
    List<int>? strokeColors,
  }) : strokeClips = List.unmodifiable(strokeClips ?? const <ui.Path?>[]),
       strokeColors = List.unmodifiable(strokeColors ?? const <int>[]),
       _strokeLengths = strokeLengths == null
           ? null
           : List.unmodifiable(strokeLengths),
       paths = List.unmodifiable(paths),
       metrics = List.unmodifiable(
         paths.expand((p) => p.computeMetrics()).toList(),
       );
  final bool isRaster;
  final bool revealPaint;
  final PaintReveal? contourReveal;
  final bool sourcePixelPaint;
  // Sample once when needed, rather than scanning every contour every frame.
  late final List<ui.Offset> paintRevealGuide = () {
    final points = <ui.Offset>[];
    for (final metric in metrics) {
      for (var i = 0; i <= 24; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / 24);
        if (tangent != null) points.add(tangent.position);
      }
    }
    return List.generate(128, (i) {
      final x = size.width * i / 127;
      var y = size.height / 2, closest = double.infinity;
      for (final point in points) {
        final distance = (point.dx - x).abs();
        if (distance < closest) {
          closest = distance;
          y = point.dy;
        }
      }
      return ui.Offset(x, y);
    });
  }();

  ui.Offset paintRevealPoint(double progress) {
    final index = progress.clamp(0.0, 1.0) * 127;
    final start = index.floor(), end = index.ceil();
    return ui.Offset.lerp(
      paintRevealGuide[start],
      paintRevealGuide[end],
      index - start,
    )!;
  }

  final ui.Image? preview;
  void paint(ui.Canvas canvas, {bool usePreviewCache = true}) {
    final cached = preview;
    if ((usePreviewCache || sourcePixelPaint) && cached != null) {
      canvas.drawImageRect(
        cached,
        ui.Offset.zero &
            ui.Size(cached.width.toDouble(), cached.height.toDouble()),
        ui.Offset.zero & size,
        ui.Paint()..filterQuality = ui.FilterQuality.low,
      );
    } else {
      canvas.drawPicture(picture);
    }
  }

  final List<ui.Path?> strokeClips;

  /// Per-contour ink for explicitly coloured text. Empty retains legacy pen ink.
  final List<int> strokeColors;
  final List<double>? _strokeLengths;
  late final List<double> strokeLengths =
      _strokeLengths?.length == metrics.length
      ? _strokeLengths!
      : List.unmodifiable(metrics.map((m) => m.length));
  late final double strokeLength = strokeLengths.fold(
    0,
    (sum, value) => sum + value,
  );
  final ui.Picture picture;
  final ui.Size size;
  final List<ui.Path> paths;
  final List<ui.PathMetric> metrics;
  final List<String> warnings;
  late final double length = metrics.fold(0, (n, p) => n + p.length);
  void dispose() {
    preview?.dispose();
    picture.dispose();
  }
}

// The prefix and run serialization preserve the existing text identity policy.
// Language-font JSON has a fixed shape; its immutable field values compare exactly
// without retaining another serialized copy of the embedded font payloads.
typedef _TextArtworkKey = ({
  String prefix,
  String fontData,
  (bool, String, String, String, String) language,
  String runs,
});

class ArtworkStore {
  ArtworkStore({this.rasterDecoder});
  final Future<ui.Image> Function(Uint8List)? rasterDecoder;
  final Map<String, Future<ui.Image>> _rasterImages = {};
  final Map<String, String> _rasterIds = {};
  final Expando<String> _rasterKeys = Expando<String>();
  final Map<Object, Future<Artwork>> _cache = {};
  bool _disposed = false;
  bool get isDisposed => _disposed;
  Future<void>? _disposal;
  final Map<String, glyph.Font> _fonts = {};
  final Map<int, ui.Image> hands = {};
  final Map<int, ui.Size> handSizes = {};
  final Map<String, ui.Size> customHandSizes = {};
  final Map<String, ui.Image> customHands = {};
  // Retain the existing string identity API; text cache entries use _cacheKey.
  String key(Graphic g) {
    final data = rasterArtwork(g);
    if (data != null) {
      return _rasterKeys[g.sourceJson] ??= (() {
        final png = data['bytes'] ?? data['png'];
        if (png is! String) throw const FormatException('Invalid image data');
        final id = _rasterIds.putIfAbsent(
          png,
          () => sha256.convert(utf8.encode(png)).toString(),
        );
        return 'raster:$id:${jsonEncode(data['crop'])}:${jsonEncode(g.sourceJson[imageElementKey])}';
      })();
    }
    return g.svg ??
        'text:${g.text}:${g.font}:${g.fontSize}:${g.bold}:${g.italic}:${g.underline}:${g.strike}:${g.color}:${g.fontData}:${jsonEncode(g.languageFonts.toJson())}:${jsonEncode(g.formatRuns.map((r) => r.toJson()).toList())}${hasCodeTextLayout(g.sourceJson) ? ':code-layout-v1' : ''}';
  }

  Object _cacheKey(Graphic g) {
    if (g.svg != null || rasterArtwork(g) != null) return key(g);
    final language = g.languageFonts;
    final _TextArtworkKey textKey = (
      prefix:
          'text:${g.text}:${g.font}:${g.fontSize}:${g.bold}:${g.italic}:${g.underline}:${g.strike}:${g.color}${hasCodeTextLayout(g.sourceJson) ? ':code-layout-v1' : ''}',
      fontData: g.fontData ?? 'null',
      language: (
        language.enabled,
        language.arabic.name,
        language.arabic.data,
        language.english.name,
        language.english.data,
      ),
      runs: jsonEncode(g.formatRuns.map((r) => r.toJson()).toList()),
    );
    return textKey;
  }

  Future<Artwork> load(Graphic g) => _disposed
      ? Future.error(StateError('Artwork store is closed'))
      : _cache.putIfAbsent(
          _cacheKey(g),
          () => rasterArtwork(g) != null
              ? _raster(g)
              : g.svg != null
              ? _svg(g.svg!)
              : _text(g),
        );

  /// Clears failed artwork attempts only for the supplied startup project.
  /// Successful artwork and normal cache hits keep their existing ownership
  /// and Future identity. This does not reset nested image/font caches.
  Future<void> discardFailedLoadsFor(Iterable<Graphic> graphics) async {
    for (final graphic in graphics) {
      if (_disposed) return;
      final key = _cacheKey(graphic);
      final pending = _cache[key];
      if (pending == null) continue;
      try {
        await pending;
      } catch (_) {
        if (!_disposed && identical(_cache[key], pending)) {
          _cache.remove(key);
        }
      }
    }
  }

  Future<Artwork> _raster(Graphic graphic) async {
    final data = rasterArtwork(graphic)!;
    final crop = rasterCrop(data);
    final image = await _rasterImages.putIfAbsent(
      (data['bytes'] ?? data['png']) as String,
      () async {
        final bytes = rasterBytes(data);
        if (rasterDecoder != null) return rasterDecoder!(bytes);
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      },
    );
    final source = ui.Rect.fromLTWH(
      crop.left * image.width,
      crop.top * image.height,
      crop.width * image.width,
      crop.height * image.height,
    );
    final style = ImageElement.of(graphic);
    final padding = style?.padding ?? 0;
    final size = ui.Size(
      source.width + padding * 2,
      source.height + padding * 2,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final outer = ui.RRect.fromRectAndRadius(
      ui.Offset.zero & size,
      ui.Radius.circular(style?.radius ?? 0),
    );
    if (style?.backgroundColor case final color?) {
      canvas.drawRRect(outer, ui.Paint()..color = ui.Color(color));
    }
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawImageRect(
      image,
      source,
      ui.Rect.fromLTWH(padding, padding, source.width, source.height),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    canvas.restore();
    if (style != null && style.borderWidth > 0) {
      final borderWidth = math.min(
        style.borderWidth,
        math.min(size.width, size.height),
      );
      canvas.drawRRect(
        outer.deflate(borderWidth / 2),
        ui.Paint()
          ..color = ui.Color(style.borderColor)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }
    final result = Artwork(
      recorder.endRecording(),
      size,
      [],
      [],
      isRaster: true,
    );
    return result;
  }

  Future<ui.Image> _decodeHand(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> loadHands() async {
    for (final (i, name) in [
      'Light-Skin',
      'Dark-Skin',
      'Cartoon',
      'ScrapBook',
    ].indexed) {
      if (_disposed) return;
      // Startup retry resumes partial hand loading without replacing live images.
      if (hands.containsKey(i)) continue;
      final data = await rootBundle.load('assets/hands/$name.png');
      final image = await _decodeHand(data.buffer.asUint8List());
      if (_disposed) {
        image.dispose();
        return;
      }
      hands[i] = image;
      handSizes[i] = pngLogicalSize(data.buffer.asUint8List(), hands[i]!);
    }
    for (final (index, hand) in additionalHands.indexed) {
      if (_disposed) return;
      if (hands.containsKey(index + 6)) continue;
      final data = await rootBundle.load('assets/hands/${hand.asset}.png');
      final image = await _decodeHand(data.buffer.asUint8List());
      if (_disposed) {
        image.dispose();
        return;
      }
      hands[index + 6] = image;
      // Match the light hand's logical height, including its PNG DPI.
      // Preserve each asset's aspect ratio; do not stretch or crop the sprite.
      final height = handSizes[0]!.height;
      handSizes[index + 6] = ui.Size(
        hands[index + 6]!.width / hands[index + 6]!.height * height,
        height,
      );
    }
  }

  Future<void> loadCustomHand(String? encoded) async {
    if (_disposed || encoded == null || customHands.containsKey(encoded)) {
      return;
    }
    final bytes = await compute(base64Decode, encoded);
    if (_disposed) return;
    final image = await _decodeHand(bytes);
    if (_disposed) {
      image.dispose();
      return;
    }
    if (customHands.containsKey(encoded)) {
      image.dispose();
      return;
    }
    customHands[encoded] = image;
    customHandSizes[encoded] = pngLogicalSize(bytes, customHands[encoded]!);
  }

  Future<Artwork> _text(Graphic g) async {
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
      if (!_fonts.containsKey(key)) {
        final bytes = g.fontData != null
            ? base64Decode(g.fontData!)
            : (await rootBundle.load(
                'assets/fonts/NotoSans-${bold ? 'Bold' : 'Regular'}.ttf',
              )).buffer.asUint8List();
        _fonts[key] = glyph.Font.parse(bytes);
      }
      return _fonts[key]!;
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
      final lines = text
          .substring(run.start, run.start + run.length)
          .split('\n');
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
            final glyphPath = glyphResult.toUiPath().transform(
              transform.storage,
            );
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

  Future<Artwork> _localSvg(
    String source,
    String penSource, {
    bool vectorPaint = false,
  }) async {
    final contour = source.contains(
      'data-mbsketch-reveal="$contourPaintReveal"',
    );
    final faithful =
        contour ||
        source.contains('data-mbsketch-reveal="$faithfulPaintReveal"');
    final pixelPaint =
        faithful &&
        source.contains('data-mbsketch-color-trace="pixel-boundary-v1"');
    final lengths = <double>[], clips = <ui.Path?>[];
    final parsed = SvgContours.parse(
      penSource,
      resolveSettledBounds: false,
      paintedOnly: vectorPaint,
      onStrokeLengths: lengths.addAll,
      onStrokeClips: clips.addAll,
    );
    final warnings = {...parsed.$2};
    final picture = await SvgPaint(source, warnings).load();
    // The generated SVG has the approved crop's explicit pixel viewport.
    // Pixel-boundary traces encode source pixels as adjacent rectangles.
    // Paint their native grid before scaling in preview AND export; independently
    // antialiasing tiny rectangles at fractional scales fades dark lettering.
    // The SVG remains vector data and no source resolution is discarded.
    final scale = vectorPaint
        ? 480 / math.max(picture.size.width, picture.size.height)
        : pixelPaint || contour
        ? 1.0
        : math.min(
            1.0,
            2048 / math.max(picture.size.width, picture.size.height),
          );
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..scale(scale)
      ..drawPicture(picture.picture);
    final temporary = recorder.endRecording();
    ui.Image? preview;
    try {
      preview = await temporary.toImage(
        math.max(1, (picture.size.width * scale).ceil()),
        math.max(1, (picture.size.height * scale).ceil()),
      );
      PaintReveal? reveal;
      if (contour) {
        final raw = (await preview.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final data = await compute(buildPaintReveal, {
          ...PaintReveal.samples(
            vectorPaint
                ? parsed.$1
                      .map(
                        (path) => path.transform(
                          Matrix4.diagonal3Values(scale, scale, 1).storage,
                        ),
                      )
                      .toList()
                : parsed.$1,
            vectorPaint ? picture.size * scale : picture.size,
            writing: localTraceWriting(penSource),
          ),
          if (vectorPaint) 'allPaintIsInk': true,
          'pixels': raw.buffer.asUint8List(),
          'width': preview.width,
          'height': preview.height,
        });
        reveal = PaintReveal.fromData(data);
        if (vectorPaint) {
          final matrix = Matrix4.diagonal3Values(
            1 / scale,
            1 / scale,
            1,
          ).storage;
          reveal = PaintReveal(
            reveal.masks.map((path) => path.transform(matrix)).toList(),
            reveal.points.map((point) => point / scale).toList(),
            reveal.surface.transform(matrix),
            reveal.hasInk,
          );
        }
      }
      if (vectorPaint) {
        preview.dispose();
        preview = null;
      }
      return Artwork(
        picture.picture,
        picture.size,
        parsed.$1,
        warnings.toList(),
        strokeLengths: lengths,
        strokeClips: clips,
        preview: vectorPaint ? null : preview,
        revealPaint: faithful,
        contourReveal: reveal,
        sourcePixelPaint: pixelPaint,
      );
    } catch (_) {
      preview?.dispose();
      picture.picture.dispose();
      rethrow;
    } finally {
      temporary.dispose();
    }
  }

  Future<Artwork> _svg(String source) async {
    ui.Rect? geometryBounds, paintBounds;
    final strokeLengths = <double>[];
    final strokeClips = <ui.Path?>[];
    final settledSource = resolveWpfStraightJoins(source);
    final penSource = localTracePenSource(source);
    if (penSource != null) return _localSvg(source, penSource);
    // Explicit vector opt-in uses the original SVG's own contours and paint.
    // Ordinary imports and legacy traces keep their existing behavior.
    if (source.contains('data-mbsketch-reveal="$contourPaintReveal"') ||
        source.contains('data-mbsketch-reveal="$faithfulPaintReveal"')) {
      final marker = XmlDocument.parse(source).rootElement
          .getAttribute('data-mbsketch-reveal');
      if (marker == contourPaintReveal || marker == faithfulPaintReveal) {
        return _localSvg(source, source, vectorPaint: true);
      }
    }
    final parsed = SvgContours.parse(
      source,
      settledPaintSource: settledSource,
      onStrokeLengths: strokeLengths.addAll,
      onStrokeClips: strokeClips.addAll,
      onBounds: (geometry, paint) {
        geometryBounds = geometryBounds?.expandToInclude(geometry) ?? geometry;
        paintBounds = paintBounds?.expandToInclude(paint) ?? paint;
      },
    );
    final warnings = {...parsed.$2};
    final picture = await SvgPaint(settledSource, warnings).load();
    if (geometryBounds == null ||
        paintBounds == null ||
        parsed.$2.isNotEmpty ||
        paintBounds!.width <= 0 ||
        paintBounds!.height <= 0) {
      return Artwork(
        picture.picture,
        picture.size,
        parsed.$1,
        warnings.toList(),
        strokeLengths: strokeLengths,
        strokeClips: strokeClips,
      );
    }
    // WPF DrawingImage fits the actual drawing bounds, not SVG document whitespace.
    // Keep vector artwork and path geometry; no raster crop or image resampling.
    final bounds = paintBounds!;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..translate(-bounds.left, -bounds.top)
      ..drawPicture(picture.picture);
    final normalized = recorder.endRecording();
    picture.picture.dispose();
    return Artwork(
      normalized,
      bounds.size,
      parsed.$1.map((path) => path.shift(-bounds.topLeft)).toList(),
      warnings.toList(),
      strokeLengths: strokeLengths,
      strokeClips: strokeClips
          .map((clip) => clip?.shift(-bounds.topLeft))
          .toList(),
    );
  }

  Future<void> dispose() => _disposal ??= _dispose();

  Future<void> _dispose() async {
    _disposed = true;
    for (final future in _cache.values.toList()) {
      try {
        (await future).dispose();
      } catch (_) {}
    }
    for (final hand in [...hands.values, ...customHands.values]) {
      hand.dispose();
    }
    for (final future in _rasterImages.values) {
      try {
        (await future).dispose();
      } catch (_) {}
    }
    _rasterImages.clear();
    _rasterIds.clear();
    _cache.clear();
    hands.clear();
    handSizes.clear();
    customHands.clear();
    customHandSizes.clear();
    _fonts.clear();
  }
}

// WPF BitmapImage uses PNG physical resolution when determining intrinsic DIP
// size. Retain it instead of shrinking all bundled hands to a guessed width.
ui.Size pngLogicalSize(Uint8List bytes, ui.Image image) {
  double dpiX = 96, dpiY = 96;
  final data = ByteData.sublistView(bytes);
  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length = data.getUint32(offset);
    if (offset + 12 + length > bytes.length) break;
    final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (type == 'pHYs' && length == 9 && bytes[offset + 16] == 1) {
      final x = data.getUint32(offset + 8), y = data.getUint32(offset + 12);
      if (x > 0) dpiX = x * .0254;
      if (y > 0) dpiY = y * .0254;
      break;
    }
    offset += length + 12;
  }
  return ui.Size(image.width * 96 / dpiX, image.height * 96 / dpiY);
}

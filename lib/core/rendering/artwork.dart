import 'contour_ink.dart';
import 'arabic_strokes.dart';
import 'letter_strokes.dart';
import 'paint_reveal.dart';
import 'stroke_route.dart';
import 'stroke_reveal.dart';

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

part 'text_artwork.dart';
part 'svg_artwork.dart';

String _writingSuffix(Graphic g) {
  final guide = writingGuide(g);
  return guide == null ? '' : ':$guide';
}

class Artwork {
  Artwork(
    this.picture,
    this.size,
    List<ui.Path> paths,
    this.warnings, {
    this.isRaster = false,
    this.revealPaint = false,
    this.contourReveal,
    this.writing,
    this.letterHeight,
    this.sourcePixelPaint = false,
    this.penStrokes = const [],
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
  final InkMotion? writing;

  /// Typical visible glyph height, excluding detached diacritics.
  final double? letterHeight;
  final bool sourcePixelPaint;
  final List<PenStroke> penStrokes;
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
  FontVariants variants,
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
        'text:${g.text}:${g.font}:${g.fontSize}:${g.bold}:${g.italic}:${g.underline}:${g.strike}:${g.color}:${g.fontData}${g.fontVariants.faces.isEmpty ? '' : jsonEncode(g.fontVariants.toJson())}:${jsonEncode(g.languageFonts.toJson())}:${jsonEncode(g.formatRuns.map((r) => r.toJson()).toList())}${_writingSuffix(g)}${hasCodeTextLayout(g.sourceJson) ? ':code-layout-v1' : ''}';
  }

  Object _cacheKey(Graphic g) {
    if (g.svg != null || rasterArtwork(g) != null) return key(g);
    final language = g.languageFonts;
    final _TextArtworkKey textKey = (
      prefix:
          'text:${g.text}:${g.font}:${g.fontSize}:${g.bold}:${g.italic}:${g.underline}:${g.strike}:${g.color}${_writingSuffix(g)}${hasCodeTextLayout(g.sourceJson) ? ':code-layout-v1' : ''}',
      fontData: g.fontData ?? 'null',
      variants: g.fontVariants,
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
              ? _buildSvgArtwork(g.svg!)
              : _buildTextArtwork(g, _fonts),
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

part of 'artwork.dart';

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

  Future<void> loadHands() => _loadHands();
  Future<void> loadCustomHand(String? encoded) => _loadCustomHand(encoded);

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

"""Install read-only resource census methods in a separate QA checkout only."""
from pathlib import Path
import preview_cleanup_observer

from qa_source_layout import resolve_artwork_owner, resolve_source_file

ROOT = Path(__file__).resolve().parents[2]

_ARTWORK = r'''
  // QA-only census: no eviction, disposal, subscriptions or persistent mirrors.
  String? auditKey(Graphic g) {
    final data = rasterArtwork(g);
    if (data == null) return _auditIdentity(ACTUAL_KEY(g));
    final encoded = data['bytes'] ?? data['png'];
    final id = _rasterIds[encoded];
    if (id == null) return null;
    return 'raster:$id:${jsonEncode(data['crop'])}:${jsonEncode(g.sourceJson[imageElementKey])}';
  }
  Map<String, Object?> get auditCounts => {
    'artworks': _cache.length, 'decodedSources': _rasterImages.length,
    'rasterIds': _rasterIds.length, 'fonts': _fonts.length,
    'artworkKeyChars': _cache.keys.fold<int>(0, (n, k) => n + _auditSize(k)),
    'encodedRasterKeyChars': _rasterImages.keys.fold<int>(0, (n, k) => n + k.length),
    'fontKeyChars': _fonts.keys.fold<int>(0, (n, k) => n + k.length),
    'hands': hands.length, 'customHands': customHands.length,
  };
  Future<Map<String, Object?>> auditSnapshot(Map<String, Set<String>> uses) async {
    final required = uses.values.expand((v) => v).toSet();
    final entries = <Map<String, Object?>>[];
    for (final entry in _cache.entries.toList()) {
      final art = await entry.value;
      final identity = _auditIdentity(entry.key);
      entries.add({
        'keyDigest': sha256.convert(utf8.encode(identity)).toString(),
        'kind': identity.startsWith('raster:') ? 'raster' : identity.startsWith('text:') ? 'text' : 'svg',
        'keyChars': _auditSize(entry.key),
        'uses': [for (final group in uses.entries) if (group.value.contains(identity)) group.key],
        'cacheOnly': !required.contains(identity),
        'pictureApproxBytes': art.picture.approximateBytesUsed,
        'paths': art.paths.length, 'metrics': art.metrics.length,
        'previewPixelBytes': art.preview == null ? 0 : art.preview!.width * art.preview!.height * 4,
      });
    }
    final raster = <Map<String, Object?>>[];
    for (final entry in _rasterImages.entries.toList()) {
      final image = await entry.value;
      final id = _rasterIds[entry.key]!;
      raster.add({
        'digest': id, 'width': image.width, 'height': image.height,
        'rgbaEstimateBytes': image.width * image.height * 4,
        'required': required.any((k) => k.startsWith('raster:$id:')),
      });
    }
    return {...auditCounts, 'entries': entries, 'raster': raster};
  }
'''
# Census identifiers must compare the same keys as the production cache.
# Only prefix and runs are separately allocated for text keys (see text_cache_observer).
ARTWORK = r"""
  String _auditIdentity(Object key) {
    if (key is String) return key;
    final text = key as _TextArtworkKey;
    final (enabled, ar, arData, en, enData) = text.language;
    return 'text:${jsonEncode([text.prefix, text.fontData, enabled, ar, arData, en, enData, text.runs])}';
  }
  int _auditSize(Object key) {
    if (key is String) return key.length;
    final text = key as _TextArtworkKey;
    return text.prefix.length + text.runs.length;
  }
""" + _ARTWORK.replace('ACTUAL_KEY', '_cacheKey')
LEGACY_ARTWORK = r"""
  String _auditIdentity(String key) => key;
  int _auditSize(String key) => key.length;
""" + _ARTWORK.replace('ACTUAL_KEY', 'key')

EDITOR = r'''
  // QA only: compute transient sets; do not retain project/plan mirrors.
  Map<String, Set<String>> auditUses() {
    Set<String> keys(Iterable<Graphic> graphics) => graphics
      .map(artworks.auditKey).whereType<String>().toSet();
    Iterable<Graphic> graphics(DoodleProject p) => p.scenes.expand((s) => s.graphics);
    return {
      'current': keys(graphics(state.project)),
      'undo': keys(_history._undo.expand(graphics)),
      'redo': keys(_history._redo.expand(graphics)),
      'clipboard': keys(_clipboard),
      'gesture': keys(_history._gestureStart == null ? [] : graphics(_history._gestureStart!)),
      'saved': keys(_saved == null ? [] : graphics(_saved!)),
      'currentPlan': keys(state.plan == null ? [] : graphics(state.plan!.project)),
    };
  }
'''


def install(checkout):
    checkout = Path(checkout).resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Observation requires a separate QA checkout')
    document = resolve_source_file(checkout, 'lib/features/editor/domain/document/editor_cubit.dart',
                                   'lib/application/editor_cubit.dart')
    for path, anchor, addition in [
        (resolve_artwork_owner(checkout), '  Future<void> dispose() => _disposal ??= _dispose();', ARTWORK),
        (document, '  void saved([DoodleProject? snapshot])', EDITOR),
    ]:
        source = path.read_text()
        if addition == EDITOR and 'final _history = _ProjectHistory();' not in source:
            addition = EDITOR.replace('_history.', '')
        if addition == ARTWORK and 'typedef _TextArtworkKey' not in source:
            addition = LEGACY_ARTWORK
        if source.count(anchor) != 1 or 'auditSnapshot' in source or 'auditUses()' in source:
            raise ValueError(f'Unexpected/already observed source: {path}')
        path.write_text(source.replace(anchor, addition + '\n' + anchor, 1))
    preview_cleanup_observer.install(checkout)

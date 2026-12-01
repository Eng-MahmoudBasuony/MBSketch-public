"""Install read-only resource census methods in a separate QA checkout only."""
from pathlib import Path
import preview_cleanup_observer

from qa_source_layout import resolve_source_file

ROOT = Path(__file__).resolve().parents[2]

ARTWORK = r'''
  // QA-only census: no eviction, disposal, subscriptions or persistent mirrors.
  String? auditKey(Graphic g) {
    final data = rasterArtwork(g);
    if (data == null) return key(g);
    final encoded = data['bytes'] ?? data['png'];
    final id = _rasterIds[encoded];
    if (id == null) return null;
    return 'raster:$id:${jsonEncode(data['crop'])}:${jsonEncode(g.sourceJson[imageElementKey])}';
  }
  Map<String, Object?> get auditCounts => {
    'artworks': _cache.length, 'decodedSources': _rasterImages.length,
    'rasterIds': _rasterIds.length, 'fonts': _fonts.length,
    'artworkKeyChars': _cache.keys.fold<int>(0, (n, k) => n + k.length),
    'encodedRasterKeyChars': _rasterImages.keys.fold<int>(0, (n, k) => n + k.length),
    'fontKeyChars': _fonts.keys.fold<int>(0, (n, k) => n + k.length),
    'hands': hands.length, 'customHands': customHands.length,
  };
  Future<Map<String, Object?>> auditSnapshot(Map<String, Set<String>> uses) async {
    final required = uses.values.expand((v) => v).toSet();
    final entries = <Map<String, Object?>>[];
    for (final entry in _cache.entries.toList()) {
      final art = await entry.value;
      entries.add({
        'keyDigest': sha256.convert(utf8.encode(entry.key)).toString(),
        'kind': entry.key.startsWith('raster:') ? 'raster' : entry.key.startsWith('text:') ? 'text' : 'svg',
        'keyChars': entry.key.length,
        'uses': [for (final group in uses.entries) if (group.value.contains(entry.key)) group.key],
        'cacheOnly': !required.contains(entry.key),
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
EDITOR = r'''
  // QA only: compute transient sets; do not retain project/plan mirrors.
  Map<String, Set<String>> auditUses() {
    Set<String> keys(Iterable<Graphic> graphics) => graphics
      .map(artworks.auditKey).whereType<String>().toSet();
    Iterable<Graphic> graphics(DoodleProject p) => p.scenes.expand((s) => s.graphics);
    return {
      'current': keys(graphics(state.project)),
      'undo': keys(_undo.expand(graphics)),
      'redo': keys(_redo.expand(graphics)),
      'clipboard': keys(_clipboard),
      'gesture': keys(_gestureStart == null ? [] : graphics(_gestureStart!)),
      'saved': keys(_saved == null ? [] : graphics(_saved!)),
      'currentPlan': keys(state.plan == null ? [] : graphics(state.plan!.project)),
    };
  }
'''


def install(checkout):
    checkout = Path(checkout).resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Observation requires a separate QA checkout')
    for current, relative, anchor, addition in [
        ('lib/core/rendering/artwork.dart', 'lib/engine/artwork.dart', '  Future<void> dispose() => _disposal ??= _dispose();', ARTWORK),
        ('lib/features/editor/application/editor_cubit.dart', 'lib/application/editor_cubit.dart', '  void saved([DoodleProject? snapshot])', EDITOR),
    ]:
        path = resolve_source_file(checkout, current, relative)
        source = path.read_text()
        if source.count(anchor) != 1 or 'auditSnapshot' in source or 'auditUses()' in source:
            raise ValueError(f'Unexpected/already observed source: {relative}')
        path.write_text(source.replace(anchor, addition + '\n' + anchor, 1))
    preview_cleanup_observer.install(checkout)

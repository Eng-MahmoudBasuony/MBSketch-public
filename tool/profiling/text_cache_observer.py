"""Read-only text-cache observations in separate QA checkouts; no production probes."""
from pathlib import Path
import preview_cleanup_observer
from qa_source_layout import resolve_source_file

ROOT = Path(__file__).resolve().parents[2]

ADDITION = r'''
  // QA-only: observe the actual cache identity, never mutate its policy.
  Object auditTextCacheKey(Graphic g) => ACTUAL_KEY(g);
  Map<String, Object?> get auditTextCacheCounts {
    var chars = 0, textEntries = 0;
    for (final key in _cache.keys) {
      if (key is String) {
        chars += key.length;
        if (key.startsWith('text:')) textEntries++;
      } else {
        final dynamic record = key;
        chars += (record.prefix as String).length + (record.runs as String).length;
        textEntries++;
      }
    }
    return {'entries': _cache.length, 'textEntries': textEntries,
      'retainedOwnedKeyChars': chars, 'fonts': _fonts.length,
      'fontKeyChars': _fonts.keys.fold<int>(0, (n, k) => n + k.length)};
  }
'''

def install(checkout):
    checkout = Path(checkout).resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Separate QA checkout required')
    path = resolve_source_file(checkout, 'lib/core/rendering/artwork.dart', 'lib/engine/artwork.dart')
    source = path.read_text()
    anchor = '  Future<void> dispose() => _disposal ??= _dispose();'
    if source.count(anchor) != 1 or 'auditTextCacheKey' in source:
        raise ValueError('Unexpected or already instrumented source')
    actual = '_cacheKey' if 'Object _cacheKey(Graphic g)' in source else 'key'
    path.write_text(source.replace(anchor, ADDITION.replace('ACTUAL_KEY', actual) + '\n' + anchor, 1))
    preview_cleanup_observer.install(checkout)

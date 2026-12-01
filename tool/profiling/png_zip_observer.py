"""Fail-closed PNG phase probes, installed only in a disposable QA checkout."""
from pathlib import Path
from qa_source_layout import resolve_source_file

ROOT = Path(__file__).resolve().parents[2]
def install(checkout):
    checkout = Path(checkout).resolve()
    if checkout == ROOT or ROOT in checkout.parents:
        raise ValueError('Separate QA checkout required')
    path = resolve_source_file(checkout, 'lib/core/media/export_service.dart', 'lib/infrastructure/export_service.dart')
    s = path.read_text()
    anchor = '    return Uint8List.fromList(ZipEncoder().encode(archive));'
    if s.count(anchor) != 1 or 'pngAudit' in s:
        raise ValueError('Unexpected production source')
    s = s.replace('class ExportService {', '''class ExportService {
  Future<void> Function(String, Map<String, Object?>)? pngAudit;
  final pngAuditTimes = <String, int>{};
  final pngAuditCounts = <String, int>{};
  Future<void> observe(String phase, Map<String, Object?> data) async {
    final sink = pngAudit;
    if (sink != null) await sink(phase, data);
  }
''', 1)
    start = s.index('  Future<Uint8List> pngSequence(')
    a, b = s[:start], s[start:]
    b = b.replace('    for (var i = 0;', '    final clock = Stopwatch();\n    for (var i = 0;', 1)
    b = b.replace('      final image = await renderer.frame(', '      clock..reset()..start();\n      final image = await renderer.frame(', 1)
    b = b.replace('      try {\n        final data', '''      pngAuditTimes['renderUs'] = (pngAuditTimes['renderUs'] ?? 0) + clock.elapsedMicroseconds;
      clock.reset();
      try {
        final data''', 1)
    b = b.replace('        totalBytes += data.length;', '''        pngAuditTimes['pngUs'] = (pngAuditTimes['pngUs'] ?? 0) + clock.elapsedMicroseconds;
        totalBytes += data.length;
        pngAuditCounts['generatedPngBytes'] = totalBytes;''', 1)
    b = b.replace('        archive.addFile(', '        clock.reset();\n        archive.addFile(', 1)
    b = b.replace('      } finally {\n        image.dispose();', '''        pngAuditTimes['addUs'] = (pngAuditTimes['addUs'] ?? 0) + clock.elapsedMicroseconds;
        pngAuditCounts['addedFrames'] = i + 1;
      } finally {
        image.dispose();''', 1)
    b = b.replace('      progress((i + 1) / count);', '''      progress((i + 1) / count);
      if (i == 0 || (i + 1) % (count ~/ 4 + 1) == 0) {
        await observe('frames', {'frames': i + 1, 'pngBytes': totalBytes});
      }''', 1)
    b = b.replace(anchor, '''    await observe('beforeZip', {'frames': count, 'pngBytes': totalBytes});
    clock..reset()..start();
    final encoded = ZipEncoder().encode(archive);
    pngAuditTimes['zipUs'] = clock.elapsedMicroseconds;
    await observe('afterZip', {'pngBytes': totalBytes, 'zipBytes': encoded.length});
    clock.reset();
    final result = Uint8List.fromList(encoded);
    pngAuditTimes['copyUs'] = clock.elapsedMicroseconds;
    await observe('afterCopy', {'zipBytes': result.length, 'encodedBytes': encoded.length, 'pngBytes': totalBytes});
    return result;''',1)
    path.write_text(a+b)

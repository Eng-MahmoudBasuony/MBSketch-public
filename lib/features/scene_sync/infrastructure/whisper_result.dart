import '../domain/sync_document.dart';

/// Preserve native timestamp evidence. Never divide a segment duration equally
/// across words. Empty/untimed tokens are rejected rather than invented.
SpeechTranscript parseWhisperResult(Map<String, dynamic> input) {
  final json = input['result'] as Map;
  final shift = input['start'] as double;
  final clipEnd = input['end'] as double;
  final words = <SpeechWord>[];
  for (final segment in json['transcription'] as List? ?? const []) {
    final text = (segment['text'] as String? ?? '').trim();
    final offsets = segment['offsets'];
    if (text.isEmpty || text.startsWith('[') || offsets is! Map) continue;
    final from = offsets['from'], to = offsets['to'];
    if (from is! num || to is! num) continue;
    final start = shift + from.toDouble() / 1000;
    final end = shift + to.toDouble() / 1000;
    if (!start.isFinite || !end.isFinite || end <= start || start >= clipEnd) {
      continue;
    }
    final tokens = (segment['tokens'] as List? ?? const [])
        .whereType<Map>()
        .where((t) => !(t['text'] as String? ?? '').startsWith('[_'))
        .toList();
    final ps = tokens
        .map((t) => t['p'])
        .whereType<num>()
        .where((p) => p.isFinite)
        .toList();
    final confidence = ps.isEmpty
        ? 0.0
        : ps.reduce((a, b) => a + b) / ps.length;
    // --max-len 1 --split-on-word returns native word-sized segments. An
    // unexpected multiword segment remains one uncertain phrase, not fake words.
    words.add(
      SpeechWord(
        text,
        start,
        end.clamp(start, clipEnd),
        text.split(RegExp(r'\s+')).length > 1
            ? 0
            : confidence.clamp(0, 1).toDouble(),
      ),
    );
  }
  return SpeechTranscript(
    words: words,
    engine: input['engine'] as String,
    fingerprint: input['fingerprint'] as String,
  );
}

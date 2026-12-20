import '../../../scene_sync/domain/sync_document.dart';

/// Full tokens only. Keep the original word boundaries for compound terms.
final class SpokenTerms {
  SpokenTerms(List<SpeechWord> words)
    : tokens = [
        for (final word in words)
          for (final token in normalize(word.text)) (text: token, word: word),
      ];

  final List<({String text, SpeechWord word})> tokens;

  static List<String> normalize(String text) => text
      .toLowerCase()
      .replaceAll(RegExp('[ـً-ْٰ]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((s) => s.isNotEmpty)
      .toList();

  static final _prefix = RegExp(r'^(?:[وف]?ال|[وف]?لل|[وفبل])(?=[ء-ي]{3,}$)');
  bool _same(String a, String b) =>
      a == b ||
      a.replaceFirst(_prefix, '') == b ||
      b.replaceFirst(_prefix, '') == a ||
      a.startsWith('ال') && a.substring(2) == b.replaceFirst(_prefix, '');

  Iterable<SpeechWord> occurrences(List<String> terms) sync* {
    final phrases = terms.map(normalize).where((p) => p.isNotEmpty).toList();
    for (var i = 0; i < tokens.length; i++) {
      for (final phrase in phrases) {
        if (i + phrase.length > tokens.length) continue;
        var valid = true;
        for (final (j, term) in phrase.indexed) {
          final t = tokens[i + j];
          if (!_same(term, t.text) ||
              j > 0 && t.word.start - tokens[i + j - 1].word.end > .55) {
            valid = false;
            break;
          }
        }
        if (valid) {
          yield tokens[i].word;
          break;
        }
      }
    }
  }
}

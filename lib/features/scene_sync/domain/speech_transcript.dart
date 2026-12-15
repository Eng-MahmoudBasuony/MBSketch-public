part of 'sync_document.dart';

class SpeechWord {
  const SpeechWord(this.text, this.start, this.end, this.confidence);
  final String text;
  final double start, end, confidence;
  Map<String, dynamic> toJson() => {
    'text': text,
    'start': start,
    'end': end,
    'confidence': confidence,
  };
  factory SpeechWord.fromJson(Map<String, dynamic> j) {
    final text = j['text'];
    final start = j['start'], end = j['end'], confidence = j['confidence'];
    if (text is! String ||
        text.trim().isEmpty ||
        text.length > 1000 ||
        start is! num ||
        !start.isFinite ||
        start < 0 ||
        end is! num ||
        !end.isFinite ||
        end <= start ||
        confidence is! num ||
        !confidence.isFinite ||
        confidence < 0 ||
        confidence > 1) {
      throw const FormatException('Invalid speech timing.');
    }
    return SpeechWord(
      text,
      start.toDouble(),
      end.toDouble(),
      confidence.toDouble(),
    );
  }
}

class SpeechTranscript {
  SpeechTranscript({
    required List<SpeechWord> words,
    required this.engine,
    required this.fingerprint,
  }) : words = List.unmodifiable(words) {
    if (words.isEmpty ||
        words.length > maxSyncWords ||
        engine.isEmpty ||
        fingerprint.isEmpty) {
      throw const FormatException('Invalid speech timing.');
    }
    var last = 0.0;
    for (final w in words) {
      SpeechWord.fromJson(w.toJson());
      if (w.start < last - syncTimeTolerance) {
        throw const FormatException('Invalid speech timing.');
      }
      last = w.start;
    }
  }
  final List<SpeechWord> words;
  final String engine, fingerprint;
  double get end => words.fold(0, (v, w) => v > w.end ? v : w.end);
  Map<String, dynamic> toJson() => {
    'words': words.map((w) => w.toJson()).toList(),
    'engine': engine,
    'fingerprint': fingerprint,
  };
  factory SpeechTranscript.fromJson(Map<String, dynamic> j) => SpeechTranscript(
    words: (j['words'] as List)
        .map((w) => SpeechWord.fromJson(Map<String, dynamic>.from(w)))
        .toList(),
    engine: j['engine'] as String,
    fingerprint: j['fingerprint'] as String,
  );
}

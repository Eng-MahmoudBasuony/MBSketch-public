import 'sync_document.dart';

List<ElementSpeechLink> parseSceneLinks(
  Map<String, dynamic> json,
  Set<String> ids,
  int words,
) {
  final values = json['links'];
  if (values is! List || values.length != ids.length) {
    throw const FormatException('Invalid scene synchronization plan.');
  }
  final seen = <String>{}, output = <ElementSpeechLink>[];
  for (final raw in values) {
    if (raw is! Map) {
      throw const FormatException('Invalid scene synchronization plan.');
    }
    final id = raw['graphicId'],
        first = raw['firstWord'],
        last = raw['lastWord'];
    final confidence = raw['confidence'], reason = raw['reason'];
    final emphasis = raw['emphasis'], mark = raw['emphasisWord'];
    final region = raw['region'], deps = raw['dependencies'];
    final extra = raw.containsKey('additionalEmphases')
        ? raw['additionalEmphases']
        : const [];
    if (extra is! List || extra.length > maxAdditionalSpeechEmphases) {
      throw const FormatException('Invalid scene synchronization plan.');
    }
    final accents = <SpeechEmphasis>[];
    for (final value in extra) {
      if (value is! Map ||
          value['kind'] is! String ||
          value['word'] is! int ||
          value['reason'] is! String ||
          value['region'] is! List ||
          !(value['region'] as List).every((v) => v is num) ||
          !SyncEmphasis.values.any((e) => e.name == value['kind'])) {
        throw const FormatException('Invalid scene synchronization plan.');
      }
      final accent = SpeechEmphasis(
        kind: SyncEmphasis.values.byName(value['kind']),
        word: value['word'],
        reason: value['reason'],
        region: List<double>.unmodifiable(
          (value['region'] as List).map((v) => (v as num).toDouble()),
        ),
      );
      if (!accent.validFor(words)) {
        throw const FormatException('Invalid scene synchronization plan.');
      }
      accents.add(accent);
    }
    if (id is! String ||
        !ids.contains(id) ||
        !seen.add(id) ||
        first is! int ||
        last is! int ||
        first < 0 ||
        last < first ||
        last >= words ||
        confidence is! num ||
        !confidence.isFinite ||
        confidence < 0 ||
        confidence > 1 ||
        reason is! String ||
        reason.length > 600 ||
        !SyncEmphasis.values.any((v) => v.name == emphasis) ||
        mark is! int ||
        mark < 0 ||
        mark >= words ||
        region is! List ||
        region.length != 4 ||
        region.any((v) => v is! num || !v.isFinite || v < 0 || v > 1) ||
        (region[2] as num) <= (region[0] as num) ||
        (region[3] as num) <= (region[1] as num) ||
        deps is! List ||
        deps.any((v) => v is! String || !ids.contains(v) || v == id)) {
      throw const FormatException('Invalid scene synchronization plan.');
    }
    output.add(
      ElementSpeechLink(
        graphicId: id,
        firstWord: first,
        lastWord: last,
        confidence: confidence.toDouble(),
        reason: reason,
        dependencies: List<String>.unmodifiable(deps),
        emphasis: SyncEmphasis.values.byName(emphasis as String),
        emphasisWord: mark,
        additionalEmphases: List.unmodifiable(accents),
        region: List<double>.unmodifiable(
          region.map((v) => (v as num).toDouble()),
        ),
      ),
    );
  }
  return List.unmodifiable(output);
}

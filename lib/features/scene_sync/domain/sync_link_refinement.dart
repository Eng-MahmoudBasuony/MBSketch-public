import 'sync_document.dart';

/// A geometry review changes only requested free teaching points. Reveal links,
/// spoken beats and already accepted points remain the original evidence.
List<ElementSpeechLink> refinePenLinks(
  List<ElementSpeechLink> baseline,
  List<ElementSpeechLink> reviewed,
  Set<String> rejectedIds,
) {
  final byId = {for (final link in reviewed) link.graphicId: link};
  if (byId.length != baseline.length ||
      reviewed.length != baseline.length ||
      baseline.any((link) => !byId.containsKey(link.graphicId))) {
    throw const FormatException('Invalid scene synchronization plan.');
  }
  return List.unmodifiable([
    for (final link in baseline)
      _refine(link, byId[link.graphicId]!, rejectedIds),
  ]);
}

ElementSpeechLink _refine(
  ElementSpeechLink original,
  ElementSpeechLink review,
  Set<String> rejected,
) {
  final id = 'sync-emphasis:${original.graphicId}';
  final primary = rejected.contains(id);
  final extras = [
    for (final (index, point) in original.additionalEmphases.indexed)
      if (!rejected.contains('$id:${index + 1}') ||
          index >= review.additionalEmphases.length)
        point
      else
        SpeechEmphasis(
          kind: review.additionalEmphases[index].kind,
          word: point.word,
          reason: review.additionalEmphases[index].reason,
          region: review.additionalEmphases[index].region,
        ),
  ];
  return ElementSpeechLink(
    graphicId: original.graphicId,
    firstWord: original.firstWord,
    lastWord: original.lastWord,
    confidence: original.confidence,
    reason: primary ? review.reason : original.reason,
    dependencies: original.dependencies,
    emphasis: primary ? review.emphasis : original.emphasis,
    emphasisWord: original.emphasisWord,
    region: primary ? review.region : original.region,
    additionalEmphases: List.unmodifiable(extras),
  );
}

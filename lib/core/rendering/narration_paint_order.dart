import '../document/domain/project.dart';

const narrationOrderKey = 'FlutterNarrationOrderV1';

/// Keep the original compositing order only while the saved playback
/// sequence is intact. Manual timeline reordering restores normal stacking.
List<int>? narrationPaintOrder(List<Graphic> layers) {
  if (layers.isEmpty ||
      !layers.first.sourceJson.containsKey(narrationOrderKey)) {
    return null;
  }
  final order = List.filled(layers.length, -1);
  for (final (i, g) in layers.indexed) {
    final record = g.sourceJson[narrationOrderKey];
    if (record is! Map ||
        record['index'] != i ||
        record['count'] != layers.length) {
      return null;
    }
    final rank = record['paint'];
    if (rank is! int || rank < 0 || rank >= order.length || order[rank] != -1) {
      return null;
    }
    order[rank] = i;
  }
  return List.unmodifiable(order);
}

List<Graphic> withPaintOrder(List<Graphic> playback, List<Graphic> paint) {
  final ranks = {for (final (i, p) in paint.indexed) p.id: i};
  return [
    for (final (i, g) in playback.indexed)
      g.copyWith(
        sourceJson: {
          ...g.sourceJson,
          narrationOrderKey: {
            'index': i,
            'paint': ranks[g.id],
            'count': paint.length,
          },
        },
      ),
  ];
}

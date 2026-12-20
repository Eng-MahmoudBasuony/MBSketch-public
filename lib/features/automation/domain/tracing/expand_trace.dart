import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/narration_paint_order.dart';

List<Graphic> expandTrace(
  List<Graphic> graphics,
  int index,
  List<Graphic> replacement,
) {
  final updated = [...graphics]..replaceRange(index, index + 1, replacement);
  final visible = graphics.where((g) => g.visible).toList();
  final ranks = narrationPaintOrder(visible);
  if (ranks == null) return updated;
  final paint = [
    for (final i in ranks)
      if (identical(visible[i], graphics[index]))
        ...replacement
      else
        visible[i],
  ];
  final ordered = withPaintOrder(
    updated.where((g) => g.visible).toList(),
    paint,
  );
  var next = 0;
  return [for (final g in updated) g.visible ? ordered[next++] : g];
}

import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';
import 'narration_services.dart';
import 'spoken_label.dart';
import 'spoken_terms.dart';

const invalidTargets = EditFailure('INVALID_WORD_TARGETS');

Map<Target, List<String>> labelTargets(List<GraphicPlan> layers, List targets) {
  final terms = <Target, List<String>>{};
  final ids = layers.map((l) => l.graphic.id).toSet();
  for (final t in targets) {
    if (t is! Map ||
        t.keys.any((k) => !{'graphicId', 'stroke', 'terms'}.contains(k)) ||
        t.values.contains(null)) {
      throw invalidTargets;
    }
    final id = t['graphicId'], stroke = t['stroke'] ?? 1, aliases = t['terms'];
    if (id is! String ||
        !ids.contains(id) ||
        stroke is! int ||
        stroke < 1 ||
        stroke > 10000 ||
        aliases is! List ||
        aliases.isEmpty ||
        aliases.length > 8 ||
        aliases.any(
          (s) =>
              s is! String || s.length > 80 || SpokenTerms.normalize(s).isEmpty,
        )) {
      throw invalidTargets;
    }
    final key = (id: id, stroke: stroke);
    if (terms.containsKey(key)) throw invalidTargets;
    terms[key] = aliases.cast<String>();
  }
  for (final l in layers) {
    final g = l.graphic;
    final label = (g.text ?? g.name).trim();
    if (label.isNotEmpty &&
        label.length <= 80 &&
        !{
          'Graphic',
          'Path',
          'Style image',
          'Style image · RGB',
        }.contains(label)) {
      terms.putIfAbsent((
        id: g.id,
        stroke: 1,
      ), () => spokenLabel(label).toList());
    }
  }
  if (terms.isEmpty) throw const EditFailure('NO_WORD_TARGETS');
  return terms;
}

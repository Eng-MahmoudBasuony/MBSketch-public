import 'package:xml/xml.dart';

import '../../../script_studio/domain/studio_artwork_validation.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../../../../core/rendering/stroke_route.dart';

typedef DrawingPart = ({Graphic graphic, int first});

/// Only split independent paths with a fixed viewport and a one-to-one
/// relationship between source paths and pen runs. Keep complex SVG intact.
List<DrawingPart> splitCenterline(GraphicPlan layer, Iterable<int> cues) {
  final g = layer.graphic;
  final whole = [(graphic: g, first: 1)];
  final cuts = {1, ...cues}.toList()..sort();
  final svg = g.svg;
  if (cuts.length < 2 ||
      svg == null ||
      svg.length > 1000000 ||
      !svg.contains('data-mbsketch-viewport="source"') ||
      !svg.contains('data-mbsketch-reveal="centerline"')) {
    return whole;
  }
  try {
    validateStudioArtwork(layer.artwork);
  } on FormatException {
    return whole;
  }
  final root = XmlDocument.parse(svg).rootElement;
  final paths = root.childElements.toList();
  final strokes = layer.artwork.penStrokes;
  if (paths.isEmpty ||
      paths.length != strokes.length ||
      cuts.first != 1 ||
      cuts.last > paths.length ||
      root.getAttribute('opacity') != null ||
      root.getAttribute('style') != null ||
      paths.any(
        (p) =>
            p.name.local != 'path' ||
            p.getAttribute('fill') != 'none' ||
            RegExp('[Mm]').allMatches(p.getAttribute('d') ?? '').length != 1,
      ) ||
      strokes.indexed.any((e) => e.$2.id != e.$1 + 1)) {
    return whole;
  }
  final result = <DrawingPart>[];
  for (final (i, first) in cuts.indexed) {
    final end = i + 1 < cuts.length ? cuts[i + 1] - 1 : paths.length;
    final part = XmlElement(
      root.name,
      root.attributes.map((a) => a.copy()),
      paths.sublist(first - 1, end).map((p) => p.copy()),
    );
    part.removeAttribute(strokeRouteAttribute);
    final graphic = g.copyWith(
      id: i == 0 ? g.id : newId(),
      name: '${g.name} · ${i + 1}',
      svg: part.toXmlString(),
      sourceJson: {...g.sourceJson}..remove(voiceClockKey),
    );
    result.add((graphic: graphic, first: first));
  }
  return result;
}

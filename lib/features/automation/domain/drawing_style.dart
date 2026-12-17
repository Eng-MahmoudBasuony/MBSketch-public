import 'package:xml/xml.dart';

import '../../../core/document/domain/drawing_hands.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/rendering/stroke_route.dart';
import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';

final class EditFailure implements Exception {
  const EditFailure(this.code);
  final String code;
}

const drawingPresets = {
  'technical': ('#102443', 1.75),
  'petrol': ('#087f84', 2.5),
  'classic': ('#202020', 3.0),
  'minimal': ('#374151', 1.0),
};
const handNames = ['Light', 'Dark', 'Cartoon', 'Scrapbook', 'Off', 'Custom'];
List<String> get hands => [
  ...handNames,
  ...additionalHands.map((h) => h.label),
];

class DrawingStyle {
  DrawingStyle(this.layer, this.settings);
  final GraphicPlan layer;
  final ProjectSettings settings;
  Graphic get graphic => layer.graphic;
  List<PenStroke> get strokes => layer.artwork.penStrokes;
  late final _optimized = optimizeTravel(
    strokes,
    outlinesFirst: layer.artwork.contourReveal != null,
  );
  late final XmlDocument? _xml =
      graphic.svg == null || graphic.svg!.length > 1000000
      ? null
      : XmlDocument.parse(graphic.svg!);
  bool get supported =>
      strokes.isNotEmpty &&
      _xml != null &&
      settings.entrance == Entrance.handDrawn &&
      layer.duration > 0 &&
      !graphic.sourceJson.containsKey('FlutterConnection') &&
      _xml.rootElement.getAttribute('data-mbsketch-writing') == null &&
      validStrokeRoute(
        strokes.map((s) => s.id).toList(),
        layer.artwork.metrics.length,
      );
  late final _pens =
      _xml?.descendants
          .whereType<XmlElement>()
          .where(
            (node) =>
                RegExp(r'^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$')
                    .hasMatch(node.getAttribute('stroke') ?? ''),
          )
          .toList() ??
      [];
  bool get canStyle =>
      supported &&
      _pens.isNotEmpty &&
      !_xml!.descendants.whereType<XmlElement>().any(
        (e) =>
            e.name.local == 'style' ||
            (e.getAttribute('style') ?? '').contains('stroke'),
      );
  Map<String, dynamic> inspect(String tool) {
    final optimized = _optimized;
    final interval = DoodleRenderer.drawingInterval(settings, layer);
    final inkSeconds = interval == null ? 0.0 : interval.end - interval.start;
    return {
      'graphicId': graphic.id,
      'hand': settings.hand,
      'entrance': settings.entrance.name,
      'strokeCount': strokes.length,
      'routeSupported': supported,
      'styleSupported': canStyle,
      'protected':
          graphic.locked ||
          graphic.groupId != null ||
          graphic.isGeneratedSpeechEmphasis,
      'travel': penTravel(strokes),
      'optimizedTravel': penTravel(optimized),
      'units': 'artwork-local',
      if (tool == 'get_drawing_style') ...{
        'hands': {
          for (final (i, name) in hands.indexed)
            if (i != 5) '$i': name,
        },
        'presets': drawingPresets.keys.toList(),
        'projectPenWidth': settings.strokeWidth,
        'projectPenColor': settings.strokeColor,
        'inkColors': _pens
            .map((e) => e.getAttribute('stroke'))
            .toSet()
            .take(32)
            .toList(),
        'inkWidths': _pens
            .map((e) => double.tryParse(e.getAttribute('stroke-width') ?? ''))
            .whereType<double>()
            .where((v) => v.isFinite)
            .toSet()
            .take(32)
            .toList(),
      },
      if (tool == 'get_strokes')
        'strokes': [
          for (final s in strokes)
            {
              'id': s.id,
              'closed': s.closed,
              'length': s.length,
              'start': [s.start.dx, s.start.dy],
              'end': [s.end.dx, s.end.dy],
            },
        ],
      if (tool == 'validate_drawing') ...{
        'fps': settings.videoRate.fps,
        'inkSeconds': inkSeconds,
        'warnings': [
          if (!supported) 'UNSUPPORTED_ROUTE',
          if (!canStyle) 'NO_EDITABLE_SOLID_INK',
          if (penTravel(optimized) < penTravel(strokes))
            'SHORTER_ROUTE_AVAILABLE',
          if (strokes.length > 1 &&
              strokes.length > inkSeconds * settings.videoRate.fps)
            'FEWER_THAN_ONE_FRAME_PER_STROKE',
        ],
        'suggestedOrder': optimized.map((s) => s.id).toList(),
      },
    };
  }

  ({Graphic graphic, ProjectSettings settings, Map<String, dynamic> details})
  change(String tool, Map<String, dynamic> args) {
    var updated = graphic;
    var project = settings;
    final details = <String, dynamic>{'operation': tool};
    if (tool == 'set_hand_style') {
      final hand = args['hand'];
      if (hand is! int || hand < 0 || hand == 5 || hand >= hands.length) {
        throw const EditFailure('INVALID_HAND');
      }
      if (hand != settings.hand) project = settings.copyWith(hand: hand);
      details.addAll({
        'beforeInk': hands[settings.hand],
        'afterInk': hands[hand],
      });
    } else {
      if (!supported) throw const EditFailure('UNSUPPORTED_ROUTE');
      final doc = _xml!;
      if (layer.penAlignedReveal) {
        doc.rootElement.setAttribute('data-mbsketch-reveal', 'centerline');
      }
      final order = strokes.map((s) => s.id).toList();
      var next = order;
      switch (tool) {
        case 'reverse_stroke':
          final id = args['strokeId'];
          if (id is! int || id <= 0 || id > order.length) {
            throw const EditFailure('INVALID_STROKE');
          }
          next = [for (final n in order) n.abs() == id ? -n : n];
        case 'reorder_strokes':
          final ids = args['order'];
          if (ids is! List ||
              ids.length != order.length ||
              ids.any((i) => i is! int) ||
              !validStrokeRoute(ids.cast<int>(), order.length)) {
            throw const EditFailure('INVALID_ORDER');
          }
          next = ids.cast<int>();
        case 'optimize_strokes':
          next = _optimized.map((s) => s.id).toList();
        case 'set_pen_style':
        case 'set_drawing_style':
          if (!canStyle) throw const EditFailure('UNSUPPORTED_INK');
          final preset = drawingPresets[args['style']];
          final color = tool == 'set_pen_style' ? args['color'] : preset?.$1;
          final width = tool == 'set_pen_style' ? args['width'] : preset?.$2;
          if (color is! String ||
              !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color) ||
              width is! num ||
              !width.isFinite ||
              width < 1 ||
              width > 12) {
            throw const EditFailure('INVALID_INK');
          }
          final widths = _pens
              .map((e) => double.tryParse(e.getAttribute('stroke-width') ?? ''))
              .whereType<double>()
              .where((w) => w.isFinite)
              .toSet();
          final before = _pens.map((e) => e.getAttribute('stroke')!).toSet();
          var changed = false;
          for (final pen in _pens) {
            if (pen.getAttribute('stroke')!.toLowerCase() !=
                    color.toLowerCase() ||
                double.tryParse(pen.getAttribute('stroke-width') ?? '') !=
                    width) {
              changed = true;
              pen.setAttribute('stroke', color.toLowerCase());
              pen.setAttribute('stroke-width', width.toString());
            }
          }
          if (changed) {
            final metadata = graphic.sourceJson['FlutterDrawingShape'];
            updated = graphic.copyWith(
              svg: doc.toXmlString(),
              sourceJson: metadata is Map
                  ? {
                      ...graphic.sourceJson,
                      'FlutterDrawingShape': {
                        ...metadata,
                        'color': int.parse(
                          'ff${color.substring(1)}',
                          radix: 16,
                        ),
                        'width': width,
                      },
                    }
                  : null,
            );
          }
          details.addAll({
            'beforeInk': [
              before.take(4).join(' · '),
              if (widths.isNotEmpty) widths.take(3).join('/'),
            ].join(' × '),
            'afterInk': '$color × $width',
          });
          if (args['optimize'] == true) {
            next = _optimized.map((s) => s.id).toList();
          }
        default:
          throw const EditFailure('INVALID_OPERATION');
      }
      if (order.join(',') != next.join(',')) {
        doc.rootElement.setAttribute(strokeRouteAttribute, next.join(','));
        updated = updated.copyWith(svg: doc.toXmlString());
        final byId = {for (final s in strokes) s.id.abs(): s};
        final routed = [
          for (final n in next)
            byId[n.abs()]!.id == n ? byId[n.abs()]! : byId[n.abs()]!.reversed,
        ];
        details.addAll({
          'beforeTravel': penTravel(strokes),
          'afterTravel': penTravel(routed),
          'order': next,
        });
      }
    }
    return (graphic: updated, settings: project, details: details);
  }
}

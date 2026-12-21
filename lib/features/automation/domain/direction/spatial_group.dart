import 'dart:ui';

import '../../../../core/document/domain/project.dart';

import 'semantic_scene_graph.dart';
import 'scene_connections.dart';

final class SpatialGroup {
  SpatialGroup(this.nodes, this.paths, this.labels, this.gap, this.graph);
  final List<Graphic> nodes;
  final List<Rect> paths;
  final List<int> labels;
  final double gap;
  final SemanticSceneGraph graph;
  int index(Rect rect) =>
      graph.ink.keys.singleWhere((i) => graph.ink[i] == rect);

  void orbit() {
    if (paths.length != 3 || labels.length != 2) return;
    final ring = paths.reduce((a, b) => a.width > b.width ? a : b);
    final bodies = paths.where((b) => b != ring).toList();
    if (bodies.length != 2) return;
    final core = bodies.where((b) => b.contains(ring.center)).toList();
    if (core.length != 1) return;
    final outer = bodies.firstWhere((b) => b != core.single);
    final direction = (ring.center.dx - outer.center.dx).sign;
    if ((outer.center.dx - ring.center.dx).abs() < ring.width * .35 ||
        (outer.center.dy - ring.center.dy).abs() > ring.height * .2) {
      return;
    }
    graph.link(
      index(outer),
      index(core.single),
      ObjectRelation.orbits,
      connector: index(ring),
    );
    for (final i in labels) {
      final x = nodes[i].rect.center.dx;
      if ((x - core.single.center.dx).abs() < core.single.width / 2) {
        graph.bind(
          i,
          index(core.single),
          (ink) => Offset(
            core.single.center.dx +
                direction * (core.single.width / 2 + gap * .65 + ink.width / 2),
            ring.center.dy,
          ),
        );
        continue;
      }
      if ((x - outer.center.dx).abs() > outer.width) continue;
      graph.bind(
        i,
        index(outer),
        (ink) => Offset(
          outer.center.dx +
              direction * (outer.width / 2 + gap * .78 + ink.width / 2),
          ring.center.dy,
        ),
      );
    }
  }

  void sequence() {
    final boxes = paths.where((b) => b.height > gap * 2).toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    if (boxes.length != labels.length ||
        boxes.length < 2 ||
        paths.length != boxes.length * 2 - 1) {
      return;
    }
    if (!connectedRow(boxes, paths, graph)) return;
    final ordered = [...labels]
      ..sort((a, b) => nodes[a].x.compareTo(nodes[b].x));
    if (boxes.indexed.any(
      (e) =>
          (e.$2.bottom - boxes.first.bottom).abs() > gap / 2 ||
          (nodes[ordered[e.$1]].rect.center.dx - e.$2.center.dx).abs() >
              e.$2.width / 2,
    )) {
      return;
    }
    for (final (j, i) in ordered.indexed) {
      graph.bind(
        i,
        index(boxes[j]),
        (ink) => Offset(
          boxes[j].center.dx,
          boxes.first.bottom + gap * .65 + ink.height / 2,
        ),
      );
    }
  }

  void descent() {
    if (paths.length != 3 || labels.length != 2) return;
    final [above, middle, below] = paths;
    if (above.bottom >= middle.top ||
        below.top <= middle.bottom ||
        paths.any((p) => (p.center.dx - middle.center.dx).abs() > gap) ||
        labels.any(
          (i) => !nodes[i].rect.center.dy.between(middle.bottom, below.top),
        )) {
      return;
    }
    labels.sort((a, b) => nodes[a].y.compareTo(nodes[b].y));
    graph.link(index(above), index(middle), ObjectRelation.fallsTo);
    graph.link(index(middle), index(below), ObjectRelation.fallsTo);
    var top = middle.bottom + gap * 1.15;
    for (final i in labels) {
      final y = top;
      graph.bind(
        i,
        index(middle),
        (ink) => Offset(middle.center.dx, y + ink.height / 2),
      );
      top += nodes[i].height + gap * .7;
    }
  }

  void measurement() {
    if (paths.length != 2 || labels.length != 1) return;
    final axis = paths.first.height < paths.last.height
        ? paths.first
        : paths.last;
    final wave = axis == paths.first ? paths.last : paths.first;
    if (axis.height > gap ||
        wave.height < gap * 2 ||
        (axis.width - wave.width).abs() > gap ||
        (axis.center.dx - wave.center.dx).abs() > gap ||
        axis.top < wave.bottom ||
        nodes[labels.single].y < axis.bottom) {
      return;
    }
    graph.link(index(axis), index(wave), ObjectRelation.measures);
    final center = axis.bottom + gap * 1.25 + nodes[labels.single].height / 2;
    graph.bind(
      labels.single,
      index(axis),
      (_) => Offset(axis.center.dx, center),
    );
  }
}

extension on double {
  bool between(double low, double high) => this > low && this < high;
}

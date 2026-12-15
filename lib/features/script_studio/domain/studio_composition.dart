import 'dart:math' as math;
import 'dart:ui';

import 'studio_document.dart';

const studioLayouts = ['free', 'hub', 'process', 'comparison'];

const _maxLayoutDrawings = 7;

extension StudioLayoutCapacity on StudioScene {
  bool get fitsBuiltInLayout =>
      elements.where((element) => !element.isText).length <= _maxLayoutDrawings;
}

// Keep the established single-heading geometry. Additional headings share a
// bounded header band; the illustration/caption area moves as one composition.
const _headingTop = .04;
const _headingHeight = .12;
const _headingGap = .02;
const _headingBandLimit = .40;
const _contentTop = .22;
const _contentBottom = .90;
const _headerContentGap = .06;

class StudioLink {
  const StudioLink(this.from, this.to, {this.arrow = false});
  final int from, to;
  final bool arrow;
  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'arrow': arrow};
  factory StudioLink.fromJson(dynamic value, int count) {
    final j = object(value);
    if (j['from'] is! int ||
        j['to'] is! int ||
        j['arrow'] is! bool ||
        j['from'] < 0 ||
        j['to'] < 0 ||
        j['from'] >= count ||
        j['to'] >= count ||
        j['from'] == j['to']) {
      throw const FormatException('Invalid scene connection');
    }
    return StudioLink(j['from'], j['to'], arrow: j['arrow']);
  }
}

/// Applies only explicitly selected layouts to new/revised plans. Existing free
/// layouts are never repositioned when a saved draft is opened.
StudioScene composeStudioScene(StudioScene scene, double aspect) {
  if (scene.layout == 'free') return scene;
  final drawings = scene.elements.indexed.where((e) => !e.$2.isText).toList();
  if (drawings.isEmpty || drawings.length > _maxLayoutDrawings) return scene;
  final headings = scene.elements.indexed
      .where((e) => e.$2.isText && e.$2.textRole == 'title')
      .map((e) => e.$1)
      .toList();
  final headerHeight = math.min(
    _headingBandLimit,
    headings.length * _headingHeight +
        math.max(0, headings.length - 1) * _headingGap,
  );
  final headingGap = headings.isEmpty
      ? 0.0
      : math.min(_headingGap, headerHeight / (2 * headings.length));
  final headingHeight = headings.isEmpty
      ? _headingHeight
      : (headerHeight - (headings.length - 1) * headingGap) / headings.length;
  final contentTop = headings.length <= 1
      ? _contentTop
      : _headingTop + headerHeight + _headerContentGap;
  final contentScale =
      (_contentBottom - contentTop) / (_contentBottom - _contentTop);
  final boxes = <int, Rect>{};
  final portrait = aspect < 1;
  final n = drawings.length;
  for (var i = 0; i < n; i++) {
    Rect box;
    if (scene.layout == 'hub' && n > 1) {
      if (i == 0) {
        box = portrait
            ? const Rect.fromLTWH(.33, .32, .34, .23)
            : const Rect.fromLTWH(.37, .30, .26, .34);
      } else {
        final row = (i - 1) ~/ 2;
        final rows = ((n - 1) / 2).ceil();
        final height = math.min(.26, .62 / rows - .09);
        box = Rect.fromLTWH(
          i.isOdd ? .06 : .76,
          .23 + row * (.62 / rows),
          .18,
          height,
        );
      }
    } else {
      final columns = portrait
          ? 2
          : (scene.layout == 'comparison' ? 2 : math.min(n, 3));
      final rows = (n / columns).ceil();
      final cellWidth = .90 / columns;
      final cellHeight = .68 / rows;
      box = Rect.fromLTWH(
        .05 + (i % columns) * cellWidth + cellWidth * .13,
        .22 + (i ~/ columns) * cellHeight,
        cellWidth * .74,
        cellHeight * .64,
      );
    }
    boxes[drawings[i].$1] = box;
  }
  final items = scene.elements.indexed.map((entry) {
    final i = entry.$1, e = entry.$2;
    Rect? box = boxes[i];
    if (e.isText && e.textRole == 'title') {
      box = Rect.fromLTWH(
        .08,
        _headingTop + headings.indexOf(i) * (headingHeight + headingGap),
        .84,
        headingHeight,
      );
    } else if (e.isText && boxes.containsKey(e.parent)) {
      final parent = boxes[e.parent]!;
      box = Rect.fromLTWH(
        math.max(.03, parent.left - .025),
        parent.bottom + .015,
        math.min(.94 - math.max(.03, parent.left - .025), parent.width + .05),
        e.text.split('\n').length > 1 ? .12 : .07,
      );
    }
    if (box == null) return e;
    if (!(e.isText && e.textRole == 'title') && headings.length > 1) {
      box = Rect.fromLTWH(
        box.left,
        contentTop + (box.top - _contentTop) * contentScale,
        box.width,
        box.height * contentScale,
      );
    }
    return StudioElement.fromJson({
      ...e.toJson(),
      'x': box.left,
      'y': box.top,
      'width': box.width,
      'height': box.height,
    });
  }).toList();
  return scene.withElements(items);
}

List<String> studioCompositionWarnings(StudioScene scene) {
  final warnings = <String>{};
  final drawings = scene.elements.where((e) => !e.isText).toList();
  if (drawings.length >= 3 && scene.links.isEmpty) {
    warnings.add('Review how the drawings relate; no connections are defined.');
  }
  for (final e in scene.elements) {
    if (e.isText && e.textRole == 'title' && e.height > .18) {
      warnings.add('The heading may dominate the board.');
    }
    if (!e.isText && e.width * e.height < .015) {
      warnings.add('Some drawings may be too small to read.');
    }
  }
  for (var i = 0; i < scene.elements.length; i++) {
    final a = scene.elements[i];
    for (var j = i + 1; j < scene.elements.length; j++) {
      final b = scene.elements[j];
      if (a.parent == j || b.parent == i) continue;
      final overlap = Rect.fromLTWH(
        a.x,
        a.y,
        a.width,
        a.height,
      ).intersect(Rect.fromLTWH(b.x, b.y, b.width, b.height));
      if (!overlap.isEmpty &&
          overlap.width * overlap.height >
              math.min(a.width * a.height, b.width * b.height) * .25) {
        warnings.add(
          'Some elements overlap. Check that the overlap is intentional.',
        );
      }
    }
  }
  return warnings.toList();
}

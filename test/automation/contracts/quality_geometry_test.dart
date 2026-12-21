import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/diagram_grip.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/label_placement.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/wider_camera.dart';

void main() {
  test('diagram grip leaves labels, locks and sparse scenes alone', () {
    final title = Graphic(text: 'Title');
    final paths = List.generate(3, (_) => Graphic(svg: '<svg/>'));
    final scene = Scene(graphics: [title, ...paths]);
    final draft = diagramGrip(scene)!;
    expect(draft.graphics.first, same(title));
    expect(
      draft.graphics.skip(1).every((g) => g.sourceJson[sketchHandKey] == true),
      isTrue,
    );
    expect(paths.first.sourceJson.containsKey(sketchHandKey), isFalse);
    expect(diagramGrip(draft), isNull);
    expect(diagramGrip(Scene(graphics: [title, ...paths.take(2)])), isNull);
    expect(
      diagramGrip(Scene(graphics: [title.copyWith(locked: true), ...paths])),
      isNull,
    );
  });
  const size = Size(960, 540);
  final label = Graphic(
    text: 'Processor',
    x: 846,
    y: 333,
    width: 244,
    height: 54,
  );
  final node = Graphic(x: 680, y: 188, width: 190, height: 110);
  Rect relocated(List<Graphic> shapes) {
    final scene = Scene(graphics: [...shapes, label]);
    return placeLabel(
      scene,
      label,
      null,
      size,
      'textOutsideBoard',
    ).first.graphics.last.rect;
  }

  test(
    'a clipped label follows its unique subject without moving the subject',
    () {
      expect(relocated([node]).center.dx, node.rect.center.dx);
      expect(relocated([node]).top, label.y);
      expect(label.x, 846);
    },
  );

  test('ambiguous subjects and blocked alignment retain the safe fallback', () {
    final fallback = relocated([]);
    expect(fallback.right, lessThan(size.width));
    expect(relocated([node, node.copyWith(x: 704)]), fallback);
    expect(
      relocated([node, Graphic(x: 650, y: 333, width: 20, height: 40)]),
      fallback,
    );
    expect(relocated([node.copyWith(visible: false)]), fallback);
  });

  test('centered focus preserves a caption gutter and both camera clocks', () {
    final scene = Scene(
      cameras: [
        CameraMove(start: 1, end: 2, toZoom: 1.35),
        CameraMove(start: 3, end: 4, fromZoom: 1.35, toZoom: 1),
      ],
    );
    const box = Rect.fromLTWH(45, 324, 158, 54);
    final moves = widenFocus(scene, 2, size, captions: [box]).first.cameras;
    final zoom = moves.first.toZoom;
    expect(zoom, greaterThan(1));
    expect(480 + (box.left - 480) * zoom, closeTo(21.6, .001));
    expect(moves.last.fromZoom, zoom);
    expect(moves.map((m) => (m.start, m.end)), [(1, 2), (3, 4)]);
    expect(scene.cameras.first.toZoom, 1.35);
  });
}

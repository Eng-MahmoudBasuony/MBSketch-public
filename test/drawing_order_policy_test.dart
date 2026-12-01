import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing_order/domain/drawing_order_policy.dart';

Graphic g(
  String id, {
  String? group,
  bool visible = true,
  bool locked = false,
}) => Graphic(id: id, groupId: group, visible: visible, locked: locked);

void main() {
  test(
    'single-row moves retain existing hidden/locked semantics and mapping',
    () {
      expect(DrawingOrderPolicy.move(['a', 'b', 'c'], 0, 2), ['b', 'c', 'a']);
      expect(DrawingOrderPolicy.move(['a', 'b'], -1, 1), isNull);
      expect(DrawingOrderPolicy.move(['a', 'b'], 0, 99), ['b', 'a']);
      expect(DrawingOrderPolicy.drawingIndexForDisplayedIndex(0, 3), 2);
      expect(DrawingOrderPolicy.drawingIndexForDisplayedIndex(2, 3), 0);
    },
  );
  test(
    'permutation rejects loss, duplication, unknown IDs and corrupt source',
    () {
      expect(
        DrawingOrderPolicy.validatePermutation(['a', 'b'], ['b', 'a']),
        isTrue,
      );
      for (final result in [
        ['a'],
        ['a', 'a'],
        ['a', 'x'],
      ]) {
        expect(
          DrawingOrderPolicy.validatePermutation(['a', 'b'], result),
          isFalse,
        );
      }
      expect(
        DrawingOrderPolicy.validatePermutation(['a', 'a'], ['a', 'a']),
        isFalse,
      );
    },
  );
  test(
    'whole scene places clicked unit first with hidden fixed and rest relative',
    () {
      final spec = DrawingOrderSpec.fromGraphics([
        g('a', group: 'group'),
        g('hidden', visible: false),
        g('b'),
        g('c', group: 'group'),
        g('locked', locked: true),
        g('d'),
      ], scope: DrawingOrderScope.scene);
      expect(spec.result([]), spec.sourceOrder);
      expect(spec.result(['b']), ['b', 'hidden', 'a', 'c', 'locked', 'd']);
      expect(spec.result(['c']), ['a', 'hidden', 'c', 'b', 'locked', 'd']);
      expect(spec.result(['locked']), ['locked', 'hidden', 'a', 'b', 'c', 'd']);
      expect(spec.result(['c', 'a']), isNull);
      expect(spec.result(['hidden']), isNull);
      expect(spec.result(['missing']), isNull);
    },
  );
  test(
    'selected slots expand visible group, retain hidden and unselected slots',
    () {
      final spec = DrawingOrderSpec.fromGraphics(
        [
          g('a', group: 'group'),
          g('other'),
          g('hidden', group: 'group', visible: false),
          g('b', group: 'group', locked: true),
          g('c'),
          g('last'),
        ],
        scope: DrawingOrderScope.selection,
        selection: {'a', 'c'},
      );
      expect(spec.eligibleIds, {'a', 'b', 'c'});
      expect(spec.result(['c']), ['c', 'other', 'hidden', 'a', 'b', 'last']);
      expect(spec.result(['other']), isNull);
      expect(spec.unitFor('b'), ['a', 'b']);
    },
  );
  test(
    'compatibility covers order/visibility/group but permits unrelated edits',
    () {
      final graphics = [g('a'), g('b')];
      final spec = DrawingOrderSpec.fromGraphics(
        graphics,
        scope: DrawingOrderScope.scene,
      );
      expect(
        spec.isCompatible([
          graphics[0].copyWith(x: 7, duration: 9, locked: true),
          graphics[1],
        ]),
        isTrue,
      );
      expect(spec.isCompatible(graphics.reversed.toList()), isFalse);
      expect(
        spec.isCompatible([graphics[0].copyWith(visible: false), graphics[1]]),
        isFalse,
      );
      expect(
        spec.isCompatible([graphics[0].copyWith(groupId: 'g'), graphics[1]]),
        isFalse,
      );
      expect(
        () => DrawingOrderSpec.fromGraphics([
          g('a'),
          g('a'),
        ], scope: DrawingOrderScope.scene),
        throwsArgumentError,
      );
    },
  );
  test(
    'empty selection and complete sequence preserve exactly all identities',
    () {
      final graphics = List.generate(120, (i) => g('$i', visible: i % 9 != 0));
      final empty = DrawingOrderSpec.fromGraphics(
        graphics,
        scope: DrawingOrderScope.selection,
      );
      expect(empty.result([]), empty.sourceOrder);
      expect(empty.units, isEmpty);
      final spec = DrawingOrderSpec.fromGraphics(
        graphics,
        scope: DrawingOrderScope.scene,
      );
      final result = spec.result(spec.eligibleIds.toList().reversed.toList())!;
      expect(
        DrawingOrderPolicy.validatePermutation(spec.sourceOrder, result),
        isTrue,
      );
      for (var i = 0; i < graphics.length; i++) {
        if (!graphics[i].visible) expect(result[i], graphics[i].id);
      }
    },
  );
}

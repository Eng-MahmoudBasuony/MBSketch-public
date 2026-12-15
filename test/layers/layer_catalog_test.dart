import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/graphic.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_catalog.dart';

void main() {
  test(
    'index preserves reversed display, committed positions and all members',
    () {
      final graphics = [
        Graphic(id: 'a', name: 'Hosted عنصر', groupId: 'group'),
        Graphic(id: 'b', name: 'الإصدار', visible: false),
        Graphic(id: 'c', name: 'Path', locked: true, groupId: 'group'),
      ];
      final catalog = LayerCatalog()..prepare(graphics, '');
      expect(catalog.ids, ['c', 'b', 'a']);
      expect(catalog.positions, {'a': 1, 'b': 2, 'c': 3});
      for (final g in graphics) {
        expect(catalog.byId[g.id], same(g));
      }
      expect(() => catalog.ids.add('bad'), throwsUnsupportedError);
      expect(() => catalog.byId.clear(), throwsUnsupportedError);
      expect(() => catalog.positions.clear(), throwsUnsupportedError);
      final ids = catalog.ids, byId = catalog.byId;
      catalog.prepare(graphics, '');
      expect(catalog.ids, same(ids));
      expect(catalog.byId, same(byId));
    },
  );

  test('one query cache invalidates only from immutable input changes', () {
    final catalog = LayerCatalog();
    final graphics = [Graphic(id: 'a', name: 'Hosted عنصر')];
    catalog.prepare(graphics, 'HOSTED');
    final ids = catalog.ids;
    catalog.prepare(graphics, 'hosted');
    expect(catalog.ids, same(ids));
    catalog.prepare(graphics, 'عنصر');
    expect(catalog.ids, ['a']);
    catalog.prepare(graphics, ' hosted');
    expect(catalog.ids, isEmpty); // Preserve literal matching; no new trimming.
    final renamed = [graphics.single.copyWith(name: 'renamed')];
    catalog.prepare(renamed, 'HOSTED');
    expect(catalog.ids, isEmpty);
    expect(catalog.byId['a'], same(renamed.single));
    catalog.prepare(graphics, 'HOSTED');
    expect(catalog.ids, ['a']);
    catalog.prepare([], '');
    expect(catalog.ids, isEmpty);
    expect(catalog.byId, isEmpty);
    expect(catalog.positions, isEmpty);
  });

  test('selection cache follows source, selection and filter without mutating them', () {
    final graphics = [for (var i = 0; i < 4; i++) Graphic(id: '$i')];
    final catalog = LayerCatalog()..prepare(graphics, '');
    final selection = Set<String>.unmodifiable({'1', '3', 'missing'});
    final all = catalog.visibleIds(selectionOnly: false, selection: selection);
    final filtered = catalog.visibleIds(
      selectionOnly: true,
      selection: selection,
    );
    expect(filtered, ['3', '1']);
    expect(
      catalog.visibleIds(selectionOnly: true, selection: selection),
      same(filtered),
    );
    expect(
      catalog.visibleIds(selectionOnly: false, selection: selection),
      same(all),
    );
    expect(catalog.visibleIds(selectionOnly: true, selection: {'2'}), ['2']);
    catalog.prepare(graphics.reversed.toList(), '');
    expect(catalog.visibleIds(selectionOnly: true, selection: selection), [
      '1',
      '3',
    ]);
    expect(() => filtered.add('bad'), throwsUnsupportedError);
    expect(selection, {'1', '3', 'missing'});
    expect(graphics.map((g) => g.id), ['0', '1', '2', '3']);
  });
}

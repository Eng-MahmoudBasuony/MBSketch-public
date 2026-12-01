import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_catalog_grid.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_item_menu.dart';

void main() {
  for (final mutable in [false, true]) {
    testWidgets(
      'catalog selection preserves ${mutable ? 'existing mutation' : 'read-only'} contract',
      (tester) async {
        final graphic = Graphic(name: 'Saved annotation', text: 'A');
        Graphic? selected;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 400,
                child: LibraryCatalogGrid(
                  catalog: const [],
                  graphics: [graphic],
                  tab: 1,
                  filter: '',
                  hasMore: false,
                  onLoadMore: () async {},
                  onAddBuiltIn: (_) async {},
                  onAddSaved: (g) => selected = g,
                  onRenameSaved: mutable ? (_, _) async {} : null,
                  onDeleteSaved: mutable ? (_) async {} : null,
                ),
              ),
            ),
          ),
        );
        expect(
          find.byType(LibraryItemMenu),
          mutable ? findsOneWidget : findsNothing,
        );
        await tester.tap(find.text(graphic.name));
        expect(selected, same(graphic));
        expect(graphic.name, 'Saved annotation');
      },
    );
  }
}

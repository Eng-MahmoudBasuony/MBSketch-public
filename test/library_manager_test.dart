import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/library_graphic_validator.dart';
import 'package:mbsketch/features/library/presentation/library_manager/library_manager.dart';

import 'library_cubit_test.dart' show MemoryLibrary;

void main() {
  testWidgets('manager searches, imports and updates saved items in RTL', (
    tester,
  ) async {
    final cubit = LibraryCubit(MemoryLibrary());
    final artworks = ArtworkStore();
    final graphic = Graphic(
      name: 'Triangle',
      svg: '<svg width="10" height="10"><path d="M0 0L10 10H0Z"/></svg>',
    );
    final scene = Scene(graphics: [graphic]);
    await tester.runAsync(() => cubit.addGraphic(graphic));
    var imports = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: LibraryManager(
              library: cubit,
              validator: LibraryGraphicValidator(artworks),
              onImport: () async {
                imports++;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Triangle'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No saved graphics found.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'triangle');
    await tester.pumpAndSettle();
    expect(find.text('Triangle'), findsOneWidget);
    await tester.tap(find.text('SVG drawing guide'));
    await tester.pumpAndSettle();
    expect(find.text('How colors appear'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Triangle'), findsOneWidget);
    await tester.tap(find.text('Import SVG'));
    expect(imports, 1);
    await tester.runAsync(() => cubit.removeGraphic(graphic.id));
    await tester.pumpAndSettle();
    expect(find.text('No saved graphics found.'), findsOneWidget);
    expect(scene.graphics.single.svg, graphic.svg);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await cubit.close();
    await artworks.dispose();
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_item_menu.dart';

void main() {
  testWidgets('rename validates blank input and saves trimmed Arabic name', (
    tester,
  ) async {
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryItemMenu(
            name: 'Original',
            onRename: (name) async {
              saved = name;
            },
            onDelete: () async {},
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Manage Original'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(saved, isNull);
    await tester.enterText(find.byType(TextFormField), '  رسمة جديدة  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(saved, 'رسمة جديدة');
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('cancel and long press do not mutate library', (tester) async {
    int changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryItemMenu(
            name: 'Original',
            onRename: (_) async {
              changes++;
            },
            onDelete: () async {
              changes++;
            },
          ),
        ),
      ),
    );
    await tester.longPress(find.byTooltip('Manage Original'));
    await tester.pumpAndSettle();
    expect(changes, 0);
    await tester.tap(find.byTooltip('Manage Original'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Changed');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(changes, 0);
  });
  testWidgets('delete requires explicit menu selection', (tester) async {
    int deletes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryItemMenu(
            name: 'Original',
            onRename: (_) async {},
            onDelete: () async {
              deletes++;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Manage Original'));
    await tester.pumpAndSettle();
    expect(deletes, 0);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deletes, 1);
  });
}

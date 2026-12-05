import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/features/design_system/presentation/typography/app_text.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/library_item_menu.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    for (final width in [560.0, 1360.0]) {
      testWidgets(
        'actual template-list filtering and saved apply $locale $width',
        (tester) async {
          final f = await LibrarySidebarFixture.open(
            tester,
            locale: locale,
            width: width,
            theme: locale == 'ar' ? ThemeMode.dark : ThemeMode.light,
          );
          await f.tab('Templates');
          String label(String name) =>
              locale == 'ar' ? arbArabicStrings[name] ?? name : name;
          List<String> names() {
            final list = tester.widget<ListView>(find.byType(ListView));
            // Inspect the real consumer's declared child order. Lazy mounting
            // depends on viewport; filtered visible targets are exercised below.
            final delegate = list.childrenDelegate as SliverChildListDelegate;
            return delegate.children
                .whereType<ListTile>()
                .map((tile) => (tile.title! as AppText).data!)
                .toList();
          }

          expect(names(), [
            ...BuiltInTemplates.names.map(label),
            'Saved Template',
          ]);
          await f.query('TITLE INTRO');
          expect(names(), [label('Title Intro')]);
          await f.query(label('Character Speaking'));
          expect(names(), [label('Character Speaking')]);
          await f.query('no matching QA template');
          expect(names(), isEmpty);
          await f.query('Saved Template');
          expect(names(), ['Saved Template']);
          final project = f.editor.state.project;
          await f.tap(find.widgetWithText(ListTile, 'Saved Template'));
          expect(
            f.editor.state.project.scenes.length,
            project.scenes.length + 1,
          );
          expect(f.editor.state.scene.id, isNot('saved-template'));
          expect(f.editor.state.scene.graphics.single.id, 'template-graphic');
          final changed = f.editor.state.project;
          f.editor.undo();
          expect(f.editor.state.project, same(project));
          f.editor.redo();
          expect(f.editor.state.project, same(changed));
          await f.tab('Shapes');
          await f.tab('Templates');
          expect(f.window.filter, 'saved template');
          expect(names(), ['Saved Template']);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'actual saved-template menu validation cancel rename delete $locale',
      (tester) async {
        final f = await LibrarySidebarFixture.open(tester, locale: locale);
        await f.tab('Templates');
        await f.query('Saved Template');
        await f.tap(find.widgetWithText(ListTile, 'Saved Template'));
        final placed = f.editor.state.project;
        final saved = f.library.state.templates.single;
        String tr(String text) =>
            locale == 'ar' ? arbArabicStrings[text] ?? text : text;
        Future<void> action(String label) async {
          final menu = find.byType(LibraryItemMenu);
          expect(menu, findsOneWidget);
          await f.tap(
            find.descendant(
              of: menu,
              matching: find.byType(PopupMenuButton<String>),
            ),
          );
          await f.tap(find.text(tr(label)));
        }

        Future<void> button(String label) => f.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(tr(label)),
          ),
        );
        await action('Rename');
        await tester.enterText(find.byType(TextFormField), '   ');
        await button('Save');
        expect(find.text(tr('Enter a name')), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), 'Cancel this draft');
        await button('Cancel');
        expect(f.library.state.templates.single, same(saved));
        await action('Rename');
        await tester.enterText(
          find.byType(TextFormField),
          '  Renamed Template نص  ',
        );
        await button('Save');
        await f.until(
          () => f.library.state.templates.single.name == 'Renamed Template نص',
        );
        expect(f.library.state.templates.single.id, saved.id);
        expect(f.editor.state.project, same(placed));
        await f.query('Renamed Template');
        await action('Delete');
        await f.until(() => f.library.state.templates.isEmpty);
        expect(f.editor.state.project, same(placed));
        expect(f.editor.state.scene.graphics.single.id, 'template-graphic');
        expect(tester.takeException(), isNull);
      },
    );
  }
}

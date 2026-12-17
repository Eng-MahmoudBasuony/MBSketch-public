import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/layers/presentation/element_exit/element_exit_cubit.dart';
import 'package:mbsketch/features/layers/presentation/element_exit/element_exit_dialog.dart';

import 'element_exit_test.dart' show square, settings;

void main() {
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  test('temporary draft borrows resources, validates, caches preparation and rejects intervening edit/undo', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        settings: settings,
        scenes: [
          Scene(graphics: [square('a')], holdDuration: 10),
        ],
      ),
    );
    addTearDown(editor.close);
    await editor.rebuild();
    final source = editor.state.project;
    final draft = ElementExitCubit(editor, {'a'});
    draft.update(enabled: true, hold: -1);
    expect(draft.state.valid, false);
    expect(draft.apply(), false);
    draft.update(hold: 1, duration: .5);
    await draft.prepare();
    final prepared = draft.state.preview;
    expect(prepared, isNotNull);
    expect(editor.state.project, same(source));
    await draft.prepare();
    expect(draft.state.preview, same(prepared));
    draft.update(hold: 2);
    expect(draft.state.preview, isNull);
    editor.add(square('b'));
    editor.undo();
    expect(draft.current, false);
    expect(draft.apply(), false);
    await draft.close();
    expect(store.isDisposed, false);
  });
  test('exit beyond scene is reported, no scene clocks extended and no-op apply has no history', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final editor = EditorCubit(
      store,
      project: DoodleProject(
        settings: settings,
        scenes: [
          Scene(graphics: [square('a')]),
        ],
      ),
    );
    addTearDown(editor.close);
    await editor.rebuild();
    final original = editor.state.project;
    final draft = ElementExitCubit(editor, {'a'});
    addTearDown(draft.close);
    expect(draft.apply(), true);
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
    draft.update(enabled: true);
    expect(draft.exceedsScene, true);
    expect(draft.apply(), true);
    expect(editor.state.scene.holdDuration, 0);
  });
  for (final locale in ['en', 'ar']) {
    for (final size in [const Size(900, 1000), const Size(640, 480)]) {
      testWidgets(
        'conditional fields, cancel and one apply preserve document in $locale $size',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = ArtworkStore();
          final editor = EditorCubit(
            store,
            project: DoodleProject(
              settings: settings,
              scenes: [
                Scene(graphics: [square('a')], holdDuration: 10),
              ],
            ),
          );
          await tester.runAsync(editor.rebuild);
          addTearDown(() async {
            await editor.close();
            store.dispose();
          });
          final source = editor.state.project;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () =>
                        showElementExitDialog(context, editor, {'a'}),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          final hide = locale == 'ar'
              ? '\u0627\u062e\u062a\u0641\u0627\u0621 \u0628\u0639\u062f \u0627\u0644\u0631\u0633\u0645'
              : 'Disappear after drawing';
          final cancel = locale == 'ar'
              ? '\u0625\u0644\u063a\u0627\u0621'
              : 'Cancel';
          final apply = locale == 'ar'
              ? '\u062a\u0637\u0628\u064a\u0642'
              : 'Apply';
          Future<void> choose() async {
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
            expect(find.byType(TextField), findsNothing);
            await tester.tap(find.byType(DropdownButtonFormField<bool>));
            await tester.pumpAndSettle();
            await tester.tap(find.text(hide).last);
            await tester.pumpAndSettle();
            expect(find.byType(TextField), findsNWidgets(2));
          }

          await choose();
          await exercisePreview(tester);
          expect(editor.state.project, same(source));
          expect(editor.canUndo, isFalse);
          await tester.tap(find.text(cancel));
          await tester.pumpAndSettle();
          expect(editor.state.project, same(source));
          expect(editor.canUndo, false);
          await choose();
          await tester.enterText(find.byType(TextField).first, '-1');
          await tester.pump();
          expect(
            tester
                .widget<FilledButton>(find.widgetWithText(FilledButton, apply))
                .onPressed,
            isNull,
          );
          await tester.enterText(find.byType(TextField).first, '2');
          await tester.pump();
          await tester.tap(find.text(apply));
          await tester.pumpAndSettle();
          expect(
            ElementExitSettings.of(editor.state.scene.graphics.single),
            isNotNull,
          );
          editor.undo();
          expect(editor.state.project, same(source));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

Future<void> exercisePreview(WidgetTester tester) async {
  Future<void> reveal(IconData icon) async {
    await tester.ensureVisible(find.byIcon(icon));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(icon));
  }

  await reveal(Icons.preview_outlined);
  await tester.pumpAndSettle();
  final slider = find.byType(Slider);
  double progress() => tester.widget<Slider>(slider).value;
  final initial = progress();
  await reveal(Icons.play_arrow);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  expect(progress(), greaterThan(initial));
  await tester.tap(find.byIcon(Icons.pause));
  await tester.pump();
  final paused = progress();
  await tester.pump(const Duration(milliseconds: 200));
  expect(progress(), paused);
  await tester.ensureVisible(slider);
  await tester.pumpAndSettle();
  await tester.tapAt(tester.getCenter(slider));
  await tester.pumpAndSettle();
  expect(progress(), closeTo(.5, .02));
}

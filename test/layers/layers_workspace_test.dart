import '../support/ui_golden_profile.dart';
import '../support/async_test_driver.dart';
import '../support/numeric_field_finder.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layers_workspace.dart';
import 'package:mbsketch/features/layers/presentation/layer_move/layer_move_dialog.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_reveal_intent.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/revealable_layer_list.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_panel_cubit.dart';

import 'layer_operations_test.dart' show svg;

void main() {
  // Desktop references use a per-test platform variant. Flutter restores it
  // before checking debug invariants; touch targets have separate coverage.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeUiGoldenProfile();
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final size in [
        const Size(300, 700),
        const Size(400, 800),
        const Size(250, 300),
        const Size(300, 430),
      ]) {
        testWidgets(
          'layers layout and real selection/move $language $brightness $size',
          (tester) async {
            tester.view.physicalSize = Size(size.width + 600, size.height);
            tester.view.devicePixelRatio = 1;
            await tester.binding.setSurfaceSize(
              Size(size.width + 600, size.height),
            );
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final art = ArtworkStore();
            final editor = EditorCubit(
              art,
              project: DoodleProject(
                scenes: [
                  Scene(
                    id: 's',
                    graphics: [
                      for (var i = 0; i < 20; i++)
                        Graphic(
                          id: 'g$i',
                          name: 'Element $i عنصر',
                          svg: svg,
                          delay: i * .1,
                        ),
                    ],
                  ),
                ],
              ),
            );
            final reveal = LayerRevealIntent(),
                key = GlobalKey<LayersWorkspaceState>();
            final panel = LayerPanelCubit(editor, reveal);
            await tester.runAsync(() async {
              await editor.rebuild();
              await Future.wait(editor.state.scene.graphics.map(art.load));
            });
            final original = editor.state.project, plan = editor.state.plan;
            await tester.pumpWidget(
              MaterialApp(
                locale: Locale(language),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                theme: MBSketchThemes.build(
                  brightness,
                  language,
                  AppearancePalette.reference,
                  workspace: true,
                ),
                home: Scaffold(
                  body: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: size.width,
                      child: BlocBuilder<EditorCubit, EditorState>(
                        bloc: editor,
                        builder: (context, state) => LayersWorkspace(
                          key: key,
                          panel: panel,
                          state: state,
                          visible: true,
                          onPreview: (_) {},
                          onReveal: (_) {},
                          onImage: (_) {},
                          onText: (_) {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tester.tap(find.byType(Checkbox).first);
            await tester.pumpAndSettle();
            expect(editor.state.selection, {'g19'});
            expect(editor.state.project, same(original));
            expect(editor.state.plan, same(plan));
            if (size.height == 430) {
              // A selected inspector must still leave enough visible rows to
              // choose a destination without first resizing another pane.
              expect(
                tester.getSize(find.byType(RevealableLayerList)).height,
                greaterThanOrEqualTo(96),
              );
            }
            if (brightness == Brightness.dark && size.width == 400) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)),
              );
              await tester.pumpAndSettle();
              await expectLater(
                find.byKey(key),
                matchesUiGoldenFile('../goldens/layers-$language-dark.png'),
              );
            }
            if (size.height > 500) {
              await tester.tap(find.byType(Checkbox).at(2));
              await tester.pumpAndSettle();
              expect(editor.state.selection, {'g19', 'g17'});
              expect(editor.canUndo, isFalse);
              final adjustment = find.descendant(
                of: numericFieldByLabel('Adjustment'),
                matching: find.byType(TextField),
              );
              expect(adjustment, findsOneWidget);
              await tester.ensureVisible(adjustment);
              await tester.enterText(adjustment, 'NaN');
              await tester.pumpAndSettle();
              final applyBatch = find.widgetWithText(
                FilledButton,
                language == 'ar' ? 'تطبيق على التحديد' : 'Apply to selection',
              );
              expect(tester.widget<FilledButton>(applyBatch).onPressed, isNull);
              expect(editor.state.project, same(original));
              await tester.enterText(adjustment, '0.5');
              await tester.pumpAndSettle();
              await tester.ensureVisible(applyBatch);
              await tester.tap(applyBatch);
              await tester.pumpAndSettle();
              expect(editor.state.scene.graphics[17].delay, 2.2);
              expect(editor.state.scene.graphics[19].delay, closeTo(2.4, 1e-9));
              expect(
                editor.state.scene.graphics[18],
                same(original.scenes.single.graphics[18]),
              );
              editor.undo();
              await tester.pumpAndSettle();
              expect(editor.state.project, same(original));
              expect(editor.canUndo, isFalse);
              editor.selectGraphics({'g17', 'g19'});
              await tester.pumpAndSettle();
              final move = find.text(
                language == 'ar' ? 'نقل التحديد' : 'Move selection',
              );
              await tester.tap(move);
              await tester.pumpAndSettle();
              expect(find.byType(LayerMoveDialog), findsOneWidget);
              expect(editor.state.project, same(original));
              await tester.tap(find.text('Element 0 عنصر').last);
              await tester.pumpAndSettle();
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 20)),
              );
              await tester.pumpAndSettle();
              if (brightness == Brightness.dark && size.width == 400) {
                await expectLater(
                  find.byType(LayerMoveDialog),
                  matchesUiGoldenFile(
                    '../goldens/layer-move-$language-dark.png',
                  ),
                );
              }
              await tester.tap(
                find.text(
                  language == 'ar' ? 'موضع في الترتيب' : 'Position in order',
                ),
              );
              await tester.pumpAndSettle();
              final position = find.descendant(
                of: numericFieldByLabel('Drawing position'),
                matching: find.byType(TextField),
              );
              expect(position, findsOneWidget);
              await tester.enterText(position, '2.5');
              await tester.pumpAndSettle();
              final applyMove = find.widgetWithText(
                FilledButton,
                language == 'ar' ? 'تطبيق النقل' : 'Apply move',
              );
              expect(tester.widget<FilledButton>(applyMove).onPressed, isNull);
              await tester.enterText(position, '2');
              await tester.pumpAndSettle();
              expect(
                tester.widget<FilledButton>(applyMove).onPressed,
                isNotNull,
              );
              expect(editor.state.project, same(original));
              await tester.tap(
                find.text(language == 'ar' ? 'يرسم أولًا' : 'Draw first'),
              );
              await tester.pumpAndSettle();
              await tester.tap(
                find.text(language == 'ar' ? 'تطبيق النقل' : 'Apply move'),
              );
              await tester.pumpAndSettle();
              expect(editor.state.scene.graphics.take(2).map((g) => g.id), [
                'g17',
                'g19',
              ]);
              editor.undo();
              await tester.pumpAndSettle();
              expect(editor.state.project, same(original));
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox());
            await panel.close();
            await editor.close();
            await disposeWidgetFixture(tester, art.dispose);
            reveal.dispose();
          },

          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
    }
  }
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/project_settings/domain/project_settings_draft.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_cubit.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_dialog.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_route.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/background_picker.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/project_settings_preview.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/async_test_driver.dart';
import '../support/ui_golden_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeUiGoldenProfile);
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  for (final language in ['ar', 'en']) {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final size in [
        const Size(1584, 991),
        const Size(1584, 959),
        const Size(1357, 852),
        const Size(560, 720),
        const Size(360, 640),
      ]) {
        testWidgets('settings workspace $language $brightness $size', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          await tester.binding.setSurfaceSize(size);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.runAsync(() async {
            await (FontLoader('MaterialIcons')
                  ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
                .load();
            for (final name in ['Inter', 'Tajawal']) {
              await (FontLoader(
                    name,
                  )..addFont(rootBundle.load('assets/fonts/$name-Regular.ttf')))
                  .load();
            }
          });
          final art = _CountingArtworkStore();
          final editor = EditorCubit(
            art,
            project: DoodleProject(
              title: 'EP01_01_Scene 6',
              settings: const ProjectSettings(
                boardBackground: BoardBackground.board,
              ),
              scenes: [
                Scene(
                  graphics: [
                    Graphic(
                      text: 'Hosted Repositories',
                      x: 40,
                      y: 24,
                      width: 700,
                      height: 100,
                    ),
                  ],
                ),
              ],
            ),
          );
          await tester.runAsync(editor.rebuild);
          final cubit = ProjectSettingsCubit(editor);
          final capture = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ar'), Locale('en')],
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
              home: RepaintBoundary(
                key: capture,
                child: Scaffold(
                  body: ProjectSettingsDialog(
                    selectCustomHand: () async => null,
                    cubit: cubit,
                    picker: FilePickerMemory(),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (size == const Size(1584, 959)) {
            final surface = find.byWidgetPredicate(
              (w) => w is SizedBox && w.width == 1250 && w.child is Column,
            );
            expect(
              tester.widget<SizedBox>(surface).height,
              850,
              reason: 'The approved desktop workspace height fits below native window chrome',
            );
          }
          final save = find.text(
            language == 'ar' ? 'حفظ التغييرات' : 'Save changes',
          );
          expect(save, findsOneWidget);
          expect(tester.getRect(save).bottom, lessThan(size.height));
          if (size == const Size(1584, 991) && brightness == Brightness.dark) {
            await expectLater(
              find.byKey(capture),
              matchesUiGoldenFile(
                '../goldens/project-settings-$language-dark.png',
              ),
            );
            await tester.runAsync(() async {
              final image =
                  await (capture.currentContext!.findRenderObject()
                          as RenderRepaintBoundary)
                      .toImage();
              try {
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final file = File(
                  'artifacts/project-settings-ui/settings-$language.png',
                );
                await file.parent.create(recursive: true);
                await file.writeAsBytes(data!.buffer.asUint8List());
              } finally {
                image.dispose();
              }
            });
          }
          ScenePainter previewPainter() =>
              tester
                      .widget<CustomPaint>(
                        find.descendant(
                          of: find.byType(ProjectSettingsPreview),
                          matching: find.byWidgetPredicate(
                            (w) =>
                                w is CustomPaint && w.painter is ScenePainter,
                          ),
                        ),
                      )
                      .painter
                  as ScenePainter;
          final previewPlan = previewPainter().plan;
          final loaded = art.loads;
          final sharedPlan = editor.state.plan;
          // Switching sections retains raw input and validates globally on save.
          await tester.enterText(
            find.byKey(const ValueKey('project-settings-title')),
            'draft title',
          );
          await tester.pump();
          cubit.select(ProjectSettingsSection.audio);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          cubit.select(ProjectSettingsSection.drawing);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          cubit.select(ProjectSettingsSection.brand);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          cubit.select(ProjectSettingsSection.video);
          await tester.pumpAndSettle();
          expect(cubit.state.title, 'draft title');
          expect(editor.state.project.title, 'EP01_01_Scene 6');
          expect(
            art.loads,
            loaded,
            reason: 'Draft controls must not reload artwork',
          );
          expect(editor.state.plan, same(sharedPlan));
          expect(
            previewPainter().plan,
            same(previewPlan),
            reason: 'Name and section edits must not trigger board repaint',
          );
          cubit.settings(
            cubit.state.settings.copyWith(
              boardBackground: BoardBackground.quietPaper,
            ),
          );
          await tester.pumpAndSettle();
          expect(previewPainter().plan, isNot(same(previewPlan)));
          expect(
            previewPainter().plan.project.settings.boardBackground,
            BoardBackground.quietPaper,
          );
          expect(art.loads, loaded);
          final backgroundPicker = tester.widget<BackgroundPicker>(
            find.byType(BackgroundPicker),
          );
          expect(backgroundPicker.backgrounds, hasLength(4));
          expect(
            backgroundPicker.backgrounds,
            contains(BoardBackground.quietPaper),
          );
          expect(editor.state.plan, same(sharedPlan));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await disposeWidgetFixture(tester, () async {
            await cubit.close();
            await editor.close();
            await art.dispose();
          });
        });
      }
    }
  }
  for (final action in ['Cancel', 'Save changes', 'barrier', 'invalid']) {
    testWidgets('route $action preserves transactional ownership', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1584, 991);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final art = ArtworkStore();
      final editor = EditorCubit(
        art,
        project: DoodleProject(title: 'original'),
      );
      final original = editor.state.project;
      Future<void>? completed;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  completed = showProjectSettingsDialog(
                    context,
                    editor: editor,
                    picker: FilePickerMemory(),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('project-settings-title')),
        'draft',
      );
      await tester.pump();
      expect(editor.state.project, same(original));
      if (action == 'invalid') {
        final dialog = tester.widget<ProjectSettingsDialog>(
          find.byType(ProjectSettingsDialog),
        );
        dialog.cubit.dimensions(width: '1919');
        dialog.cubit.select(ProjectSettingsSection.brand);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        final error = find.text('Even dimensions: 64–8192; max 33.5 MP');
        expect(error, findsOneWidget);
        expect(
          tester.getRect(error).bottom,
          lessThan(tester.view.physicalSize.height),
        );
        expect(editor.state.project, same(original));
        await tester.tap(find.text('Cancel'));
      } else if (action == 'barrier') {
        await tester.tapAt(const Offset(8, 8));
      } else {
        await tester.tap(find.text(action));
      }
      await tester.pumpAndSettle();
      await completed;
      expect(find.byType(ProjectSettingsDialog), findsNothing);
      if (action == 'Save changes') {
        expect(editor.state.project.title, 'draft');
        editor.undo();
        expect(editor.state.project, same(original));
        expect(editor.canUndo, isFalse);
        editor.redo();
        final reopened = DoodleProject.decode(editor.state.project.encode());
        expect(reopened.title, 'draft');
        expect(reopened.id, original.id);
        expect(
          reopened.scenes.map((s) => s.toJson()).toList(),
          DoodleProject.decode(original.encode()).scenes
              .map((s) => s.toJson())
              .toList(),
        );
      } else {
        expect(editor.state.project, same(original));
        expect(editor.canUndo, isFalse);
      }
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, () async {
        await editor.close();
        await art.dispose();
      });
    });
  }
}

class _CountingArtworkStore extends ArtworkStore {
  int loads = 0;
  @override
  Future<Artwork> load(Graphic graphic) {
    loads++;
    return super.load(graphic);
  }
}

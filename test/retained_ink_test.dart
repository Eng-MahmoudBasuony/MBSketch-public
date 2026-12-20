import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/project_settings_cubit.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/project_drawing_form.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const original = ProjectSettings(sourceJson: {'Other': 42});
  final retained = original.copyWith(retainPressureInk: true);
  test('retention is opt-in and switching it off removes saved metadata', () {
    final project = DoodleProject(settings: retained, scenes: [Scene()]);
    final saved = DoodleProject.decode(project.encode()).settings;
    expect(saved.retainPressureInk, isTrue);
    expect(saved.toJson()['Other'], 42);
    expect(original.toJson(), isNot(contains('MBSketchRetainPressureInk')));
    expect(
      saved.copyWith(retainPressureInk: false).toJson(),
      original.toJson(),
    );
  });

  for (final language in ['en', 'ar']) {
    testWidgets(
      'retained ink in $language stays in draft until apply and supports undo',
      (tester) async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final editor = EditorCubit(
          store,
          project: DoodleProject(scenes: [Scene()]),
        );
        addTearDown(editor.close);
        final draft = ProjectSettingsCubit(editor);
        addTearDown(draft.close);
        Future<void> showForm() => tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProjectDrawingForm(
                  cubit: draft,
                  onPickHand: () {},
                  onPickCustomHand: () {},
                  inkColors: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
        await showForm();
        final label = find.text(
          language == 'ar'
              ? 'الاحتفاظ بأثر ضغط القلم بعد الرسم'
              : 'Keep pen pressure after drawing',
        );
        await tester.ensureVisible(label);
        await tester.tap(label);
        expect(draft.state.settings.retainPressureInk, isTrue);
        expect(editor.state.project.settings.retainPressureInk, isFalse);
        await showForm();
        final brush = find.text(language == 'ar' ? 'فرشاة' : 'Brush');
        await tester.ensureVisible(brush);
        await tester.tap(brush);
        await showForm();
        final strength = find.byType(Slider);
        await tester.ensureVisible(strength);
        await tester.tap(strength);
        const expected = (style: PenStyle.brush, strength: 50);
        expect(draft.state.settings.penInk, expected);
        expect(draft.apply(), isTrue);
        expect(editor.state.project.settings.retainPressureInk, isTrue);
        editor.undo();
        expect(editor.state.project.settings.retainPressureInk, isFalse);
        expect(editor.state.project.settings.penInk, defaultPenInk);
        editor.redo();
        expect(editor.state.project.settings.penInk, expected);
        expect(editor.state.project.settings.retainPressureInk, isTrue);
      },
    );
  }

  test('retained lettering matches in preview, edit and export without leaking into original', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final scene = Scene(
      graphics: [
        Graphic(
          text: 'FTP',
          fontSize: 80,
          duration: 2,
          sourceJson: const {writingKey: latinGuide},
        ),
      ],
    );
    final plan = await ScenePlan.build(scene, original, store);
    final renderer = DoodleRenderer(store);
    Future<Uint8List> pixels(
      ProjectSettings settings, {
      bool edit = false,
      bool preview = true,
      bool completed = false,
    }) async {
      final record = ui.PictureRecorder();
      renderer.paintInk(
        Canvas(record),
        settings,
        plan.paintOrder,
        completed ? 0 : plan.duration,
        editing: edit,
        completedArtwork: completed,
        showHand: false,
        usePreviewCache: preview,
      );
      final picture = record.endRecording();
      final image = await picture.toImage(256, 160);
      picture.dispose();
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    }

    final before = await pixels(original);
    final after = await pixels(retained);
    expect(after.any((value) => value > 0), isTrue);
    expect(after, isNot(equals(before)));
    expect(await pixels(retained, edit: true), after);
    expect(await pixels(retained, completed: true), after);
    expect(await pixels(retained, preview: false), after);
    final marker = retained.copyWith(
      penInk: (style: PenStyle.marker, strength: 100),
    );
    expect(await pixels(marker), isNot(equals(after)));
    expect(await pixels(retained), after);
    expect(await pixels(original), before);
  });
}

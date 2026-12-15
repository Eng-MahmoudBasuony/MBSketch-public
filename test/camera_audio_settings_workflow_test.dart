import 'support/arb_catalog.dart';
import 'support/numeric_field_finder.dart';

import 'support/async_test_driver.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_panel.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_settings_content.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/project_video_form.dart';

import 'library_sidebar_workflow_test.dart'
    show LibrarySidebarFixture, librarySidebarSvg;
import 'template_addition_workflow_test.dart'
    show openTemplateFixture, installTemplateAudioHost;

// Existing public handler entry points are deliberate test boundaries. They
// open the real consumer dialogs; injected context edits are not a claim that
// the native modal barrier permits equivalent pointer interaction.
class SettingsApplicationFixture {
  SettingsApplicationFixture(this.base);
  final LibrarySidebarFixture base;
  dynamic get window => base.window;
  EditorCubit get editor => base.editor;
  WidgetTester get tester => base.tester;
  Finder get dialog => find.byType(Dialog).last;
  Finder text(String english) => find.descendant(
    of: dialog,
    matching: find.text(
      expectedUiText(window.context as BuildContext, english),
    ),
  );
  Future<void> action(String english) async {
    final target = text(english);
    await tester.ensureVisible(target);
    await base.tap(target);
  }

  Future<void> number(String label, double value) async {
    final finder = find.descendant(
      of: dialog,
      matching: numericFieldByLabel(label),
    );
    expect(
      finder,
      findsOneWidget,
      reason: 'Expected the rendered $label field.',
    );
    // Existing actual NumericField intent; label is often below the preview.
    tester.widget<NumericField>(finder).onChanged(value);
    await base.settle();
  }

  Future<void> open() async {
    await base.until(() => find.byType(Dialog).evaluate().isNotEmpty);
    await base.settle();
    // Scene-audio preparation disables edit controls while real decoding runs.
    // Exercise user intents only after the existing UI is ready to accept them.
    await base.until(
      () => find
          .descendant(
            of: dialog,
            matching: find.byWidgetPredicate(
              (w) => w is AbsorbPointer && w.absorbing,
            ),
          )
          .evaluate()
          .isEmpty,
    );
  }

  static Future<SettingsApplicationFixture> create(
    WidgetTester tester, {
    String locale = 'en',
    bool audio = false,
  }) async {
    if (audio) {
      await tester.runAsync(installTemplateAudioHost);
    }
    final f = SettingsApplicationFixture(
      audio
          ? await openTemplateFixture(tester, locale: locale)
          : await LibrarySidebarFixture.open(tester, locale: locale),
    );
    if (audio) {
      final data = await tester.runAsync(
        () => rootBundle.load('assets/sounds/writing_pencil.wav'),
      );
      final clip = AudioClip(
        name: 'original.wav',
        data: base64Encode(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
        trimStart: .2,
        trimEnd: 2,
        volume: .35,
      );
      f.editor.change(
        f.editor.state.project.copyWith(
          music: clip,
          scenes: [f.editor.state.scene.copyWith(voiceover: clip)],
        ),
      );
      await f.base.settle();
    }
    return f;
  }
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets('camera original dialog values and cancellation $locale', (
      tester,
    ) async {
      final f = await SettingsApplicationFixture.create(tester, locale: locale);
      final originalProject = f.editor.state.project;
      final original = CameraMove(id: 'camera-original', start: 1, end: 3);
      final Future<CameraMove?> pending = f.window.cameraDialog(original);
      await f.open();
      await f.number('Start time (s)', 2);
      await f.number('End time (s)', 4);
      await f.number('Start zoom', -1);
      await f.action('Apply');
      final result = (await pending)!;
      expect(result.id, original.id);
      expect(result.start, 2);
      expect(result.end, 4);
      expect(result.fromZoom, .01);
      expect(f.editor.state.project, same(originalProject));
      final Future<CameraMove?> cancelled = f.window.cameraDialog(original);
      await f.open();
      await f.number('Start time (s)', -1);
      await f.action('Cancel');
      expect(await cancelled, isNull);
      expect(f.editor.state.project, same(originalProject));
      expect(tester.takeException(), isNull);
    });

    testWidgets('camera invalid result uses original FormatException $locale', (
      tester,
    ) async {
      final f = await SettingsApplicationFixture.create(tester, locale: locale);
      final Future<CameraMove?> pending = f.window.cameraDialog();
      final expected = expectLater(
        pending,
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Camera end must follow its start.',
          ),
        ),
      );
      await f.open();
      await f.number('End time (s)', 0);
      await f.action('Apply');
      await expected;
      expect(tester.takeException(), isNull);
    });

    testWidgets('camera current versus captured override overlap $locale', (
      tester,
    ) async {
      final f = await SettingsApplicationFixture.create(tester, locale: locale);
      final initialScene = f.editor.state.scene.copyWith(
        graphics: [
          ...f.editor.state.scene.graphics,
          Graphic(id: 'focus-target', svg: librarySidebarSvg),
        ],
      );
      f.editor.replaceScene(initialScene);
      await f.base.settle();
      const focus = FocusEffect(
        id: 'existing-focus',
        targetId: 'focus-target',
        start: 0,
      );
      final overlap = CameraMove(
        sourceJson: {FocusEffect.key: focus.toJson()},
        start: 0,
        end: 3,
      );
      final Future<CameraMove?> current = f.window.cameraDialog();
      final expected = expectLater(
        current,
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Focus overlaps an existing camera effect. Choose another time.',
          ),
        ),
      );
      await f.open();
      f.editor.replaceScene(initialScene.copyWith(cameras: [overlap]));
      await f.base.settle();
      await f.action('Apply');
      await expected;
      final Future<CameraMove?> override = f.window.cameraDialog(
        null,
        initialScene,
      );
      await f.open();
      await f.action('Apply');
      expect(await override, isNotNull);
      expect(f.editor.state.scene.cameras.single, same(overlap));
      expect(tester.takeException(), isNull);
    });

    for (final voice in [false, true]) {
      testWidgets(
        'audio original apply/cancel/history current target $locale voice=$voice',
        (tester) async {
          final f = await SettingsApplicationFixture.create(
            tester,
            locale: locale,
            audio: true,
          );
          final original = f.editor.state.project;
          final oldClip = voice
              ? f.editor.state.scene.voiceover as AudioClip
              : f.editor.state.project.music as AudioClip;
          final Future<void> pending = f.window.audioSettings(voice);
          await f.open();
          expect(find.byType(AudioSettingsContent), findsOneWidget);
          await f.number('Trim start (seconds)', .5);
          await f.number('Trim end (seconds)', 3);
          final content = tester.widget<AudioSettingsContent>(
            find.byType(AudioSettingsContent),
          );
          content.onVolume(.6);
          content.onDrawingOnly?.call(true);
          await f.base.settle();
          // Unrelated edits are injected through the existing Cubit while modal.
          f.editor.change(
            f.editor.state.project.copyWith(title: 'Unrelated current title'),
          );
          final beforeApply = f.editor.state.project;
          await f.action('Apply');
          if (voice) {
            // Unified narration drafts reject intervening document edits.
            expect(f.editor.state.project, same(beforeApply));
            await f.action('Cancel');
            await pumpPendingOperation(tester, pending);
            final retry = f.window.audioSettings(true);
            await f.open();
            await f.number('Trim start (seconds)', .5);
            await f.number('Trim end (seconds)', 3);
            tester
                .widget<AudioSettingsContent>(find.byType(AudioSettingsContent))
                .onVolume(.6);
            await f.base.settle();
            await f.action('Apply');
            await pumpPendingOperation(tester, retry);
          } else {
            await pumpPendingOperation(tester, pending);
          }
          final next = voice
              ? f.editor.state.scene.voiceover as AudioClip
              : f.editor.state.project.music as AudioClip;
          expect(next.data, oldClip.data);
          expect(next.name, oldClip.name);
          expect(next.trimStart, .5);
          expect(next.trimEnd, 3);
          expect(next.volume, .6);
          expect(next.drawingOnly, !voice);
          expect(f.editor.state.project.title, 'Unrelated current title');
          final applied = f.editor.state.project;
          f.editor.undo();
          expect(f.editor.state.project, same(beforeApply));
          f.editor.redo();
          expect(f.editor.state.project, same(applied));
          final Future<void> cancelled = f.window.audioSettings(voice);
          await f.open();
          await f.number('Trim start (seconds)', .8);
          await f.action('Cancel');
          await cancelled;
          expect(f.editor.state.project, same(applied));
          expect(original, isNot(same(applied)));
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'audio invalid Apply disabled but removal preserved $locale voice=$voice',
        (tester) async {
          final f = await SettingsApplicationFixture.create(
            tester,
            locale: locale,
            audio: true,
          );
          final original = f.editor.state.project;
          final Future<void> pending = f.window.audioSettings(voice);
          await f.open();
          await f.number('Trim start (seconds)', 5);
          await f.number('Trim end (seconds)', 1);
          final apply = find.ancestor(
            of: f.text('Apply'),
            matching: find.byType(FilledButton),
          );
          expect(tester.widget<FilledButton>(apply).onPressed, isNull);
          await f.action('Remove audio');
          if (voice) await f.action('Apply');
          await pumpPendingOperation(tester, pending);
          expect(
            voice
                ? f.editor.state.scene.voiceover
                : f.editor.state.project.music,
            isNull,
          );
          f.editor.undo();
          expect(f.editor.state.project, same(original));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final voice in [false, true]) {
    testWidgets(
      'audio original bytes apply to latest project/scene voice=$voice',
      (tester) async {
        final f = await SettingsApplicationFixture.create(tester, audio: true);
        final oldClip = voice
            ? f.editor.state.scene.voiceover as AudioClip
            : f.editor.state.project.music as AudioClip;
        final Future<void> pending = f.window.audioSettings(voice);
        await f.open();
        final target = DoodleProject(
          title: 'New target',
          scenes: [Scene(id: 'new-target-scene')],
        );
        f.editor.load(target);
        await f.base.settle();
        await f.number('Trim start (seconds)', .75);
        await f.action('Apply');
        if (voice) {
          expect(f.editor.state.project, same(target));
          await f.action('Cancel');
          await pumpPendingOperation(tester, pending);
          expect(f.editor.state.scene.audioClips, isEmpty);
          expect(tester.takeException(), isNull);
          return;
        }
        await pumpPendingOperation(tester, pending);
        expect(f.editor.state.project.id, target.id);
        expect(f.editor.state.scene.id, 'new-target-scene');
        final next = voice
            ? f.editor.state.scene.voiceover as AudioClip
            : f.editor.state.project.music as AudioClip;
        expect(next.data, oldClip.data);
        expect(next.trimStart, .75);
        f.editor.undo();
        expect(f.editor.state.project, same(target));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'scene local draft retains latest nested voice and outer cancellation',
    (tester) async {
      final f = await SettingsApplicationFixture.create(tester, audio: true);
      final Future<void> outer = f.window.sceneSettings();
      await f.open();
      final name = find
          .descendant(of: f.dialog, matching: find.byType(TextFormField))
          .first;
      await tester.enterText(name, 'Local scene draft');
      await f.base.settle();
      // Actual visible nested SettingsAction uses original captured audio.
      await f.action('original.wav');
      await f.base.until(
        () => find.byType(AudioSettingsContent).evaluate().isNotEmpty,
      );
      await f.number('Trim start (seconds)', .9);
      await f.action('Apply');
      await f.base.until(
        () => find.byType(AudioSettingsContent).evaluate().isEmpty,
      );
      final voiceApplied = f.editor.state.project;
      expect(f.editor.state.scene.name, isNot('Local scene draft'));
      expect(f.editor.state.scene.voiceover!.trimStart, .9);
      await f.action('Cancel');
      await outer;
      expect(f.editor.state.project, same(voiceApplied));
      final Future<void> applyOuter = f.window.sceneSettings();
      await f.open();
      await tester.enterText(
        find
            .descendant(of: f.dialog, matching: find.byType(TextFormField))
            .first,
        'Applied scene',
      );
      final voice = f.editor.state.scene.voiceover;
      await f.action('Apply');
      await applyOuter;
      expect(f.editor.state.scene.name, 'Applied scene');
      expect(f.editor.state.scene.voiceover, same(voice));
      f.editor.undo();
      expect(f.editor.state.project, same(voiceApplied));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'project route retains raw fields, merges latest scene changes and cancels locally',
    (tester) async {
      final f = await SettingsApplicationFixture.create(tester);
      final Future<void> pending = f.window.projectSettings();
      await f.open();
      final title = find.byKey(const ValueKey('project-settings-title'));
      await tester.enterText(title, 'Local project title');
      await f.base.settle();
      final panel = tester.widget<ProjectVideoForm>(
        find.byType(ProjectVideoForm),
      );
      final widthController = panel.width;
      final heightController = panel.height;
      final width = find.byWidgetPredicate(
        (w) => w is TextField && identical(w.controller, widthController),
      );
      await tester.enterText(width, '1e');
      final target = f.editor.state.project.copyWith(
        scenes: [f.editor.state.scene.copyWith(name: 'latest scene edit')],
      );
      f.editor.change(target);
      await f.base.settle();
      final rebuilt = tester.widget<ProjectVideoForm>(
        find.byType(ProjectVideoForm),
      );
      expect(rebuilt.width, same(widthController));
      expect(rebuilt.height, same(heightController));
      expect(widthController.text, '1e');
      await f.action('Save changes');
      expect(
        find.text('Even dimensions: 64–8192; max 33.5 MP'),
        findsOneWidget,
      );
      expect(f.editor.state.project, same(target));
      await tester.enterText(
        width,
        '${target.settings.outputSize.width.round()}',
      );
      await f.action('Save changes');
      await pumpPendingOperation(tester, pending);
      expect(f.editor.state.project.id, target.id);
      expect(f.editor.state.project.title, 'Local project title');
      expect(f.editor.state.scene, same(target.scenes.single));
      final applied = f.editor.state.project;
      final Future<void> cancel = f.window.projectSettings();
      await f.open();
      await tester.enterText(
        find.byKey(const ValueKey('project-settings-title')),
        'Discarded title',
      );
      await f.action('Cancel');
      await cancel;
      expect(f.editor.state.project, same(applied));
      f.editor.undo();
      expect(f.editor.state.project, same(target));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'project route rejects a replacement document without losing its edits',
    (tester) async {
      final f = await SettingsApplicationFixture.create(tester);
      final Future<void> pending = f.window.projectSettings();
      await f.open();
      await tester.enterText(
        find.byKey(const ValueKey('project-settings-title')),
        'Old draft',
      );
      final target = DoodleProject(
        title: 'New target',
        scenes: [Scene(name: 'New scene')],
      );
      f.editor.load(target);
      await f.base.settle();
      await f.action('Save changes');
      expect(
        find.text(
          'Project settings changed. Reopen this dialog to review the latest values.',
        ),
        findsOneWidget,
      );
      expect(f.editor.state.project, same(target));
      expect(f.editor.canUndo, isFalse);
      await f.action('Cancel');
      await pumpPendingOperation(tester, pending);
      expect(f.editor.state.project, same(target));
      expect(tester.takeException(), isNull);
    },
  );
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'visible Scene and Project Settings launch then cancel $locale',
      (tester) async {
        final f = await SettingsApplicationFixture.create(
          tester,
          locale: locale,
        );
        final original = f.editor.state.project;
        for (final title in ['Scene Settings', 'Project Settings']) {
          final button = find.ancestor(
            of: find.text(
              expectedUiText(f.window.context as BuildContext, title),
            ),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          expect(button, findsOneWidget);
          await f.base.tap(button);
          await f.open();
          expect(f.text(title), findsOneWidget);
          await f.action('Cancel');
          expect(f.editor.state.project, same(original));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('nested camera belongs to scene draft until outer Apply', (
    tester,
  ) async {
    final f = await SettingsApplicationFixture.create(tester);
    final original = f.editor.state.project;
    final Future<void> pending = f.window.sceneSettings();
    await f.open();
    await f.action('Add Camera Effect');
    await f.base.until(() => find.byType(CameraPanel).evaluate().isNotEmpty);
    expect(find.byType(CameraPanel), findsOneWidget);
    expect(find.byType(CameraCanvas), findsOneWidget);
    await f.number('Movement duration (s)', 4);
    await f.action('Save movement');
    await f.base.until(() => find.byType(CameraPanel).evaluate().isEmpty);
    expect(f.editor.state.project, same(original));
    expect(
      find.text(
        expectedUiText(
          f.window.context as BuildContext,
          'Camera {start}s → {end}s',
          {'start': 0.0, 'end': 4.0},
        ),
      ),
      findsOneWidget,
    );
    await f.action('Cancel');
    await pumpPendingOperation(tester, pending);
    expect(f.editor.state.project, same(original));
    expect(tester.takeException(), isNull);
  });
  for (final kind in ['camera', 'voice', 'music', 'scene', 'project']) {
    testWidgets('unmount actual open $kind dialog without applying', (
      tester,
    ) async {
      final f = await SettingsApplicationFixture.create(
        tester,
        audio: kind == 'voice' || kind == 'music',
      );
      final original = f.editor.state.project;
      final Future<dynamic> pending = switch (kind) {
        'camera' => f.window.cameraDialog(),
        'voice' => f.window.audioSettings(true),
        'music' => f.window.audioSettings(false),
        'scene' => f.window.sceneSettings(),
        _ => f.window.projectSettings(),
      };
      // Observe completion safely; Navigator disposal does not promise a
      // dialog result. This characterizes no-Apply unmount, not a fictional
      // result delivered by the user after the dialog has been disposed.
      final errors = <Object>[];
      pending.then<void>(
        (_) {},
        onError: (Object e, StackTrace stack) {
          errors.add(e);
        },
      );
      await f.open();
      await tester.pumpWidget(const SizedBox());
      await f.base.settle();
      expect(f.window.mounted, isFalse);
      expect(f.editor.isClosed, isTrue);
      expect(f.editor.state.project, same(original));
      expect(errors, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('visible settings buttons open their nested audio consumer', (
    tester,
  ) async {
    final f = await SettingsApplicationFixture.create(tester, audio: true);
    final original = f.editor.state.project;
    for (final title in ['Scene Settings', 'Project Settings']) {
      final button = find.ancestor(
        of: find.text(title),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      await f.base.tap(button);
      await f.open();
      if (title == 'Project Settings') await f.action('Editing & audio');
      await f.action('original.wav');
      await f.base.until(
        () => find.byType(AudioSettingsContent).evaluate().isNotEmpty,
      );
      expect(find.byType(AudioSettingsContent), findsOneWidget);
      await f.action('Cancel');
      await f.base.until(
        () => find.byType(AudioSettingsContent).evaluate().isEmpty,
      );
      await f.action('Cancel');
      expect(f.editor.state.project, same(original));
    }
    expect(tester.takeException(), isNull);
  });
}

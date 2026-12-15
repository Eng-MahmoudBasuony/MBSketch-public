import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_panel.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/preview_range_dialog.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/features/design_system/presentation/widgets/timing_field.dart';

import 'camera_audio_settings_workflow_test.dart'
    show SettingsApplicationFixture;
import 'library_sidebar_workflow_test.dart'
    show LibrarySidebarFixture, librarySidebarSvg;

Future<SettingsApplicationFixture> retainedFixture(
  WidgetTester tester,
  String locale,
) async {
  final f = await SettingsApplicationFixture.create(tester, locale: locale);
  f.editor.load(
    DoodleProject(
      scenes: [
        Scene(
          id: 'focus-scene',
          holdDuration: 8,
          graphics: [
            Graphic(
              id: 'focus-target',
              name: 'عنصر Target',
              svg: librarySidebarSvg,
              width: 40,
              height: 20,
              duration: 10,
            ),
            Graphic(id: 'other-target', svg: librarySidebarSvg, duration: 1),
          ],
        ),
        Scene(id: 'other-scene', holdDuration: 5),
      ],
    ),
  );
  f.editor.select('focus-target');
  await f.base.until(() => !f.editor.state.busy && f.editor.state.plan != null);
  await f.base.settle();
  return f;
}

Graphic target(SettingsApplicationFixture f) =>
    f.editor.state.scene.graphics.firstWhere((g) => g.id == 'focus-target');
Future<void> focusOpen(SettingsApplicationFixture f) =>
    f.base.until(() => find.byType(CameraPanel).evaluate().isNotEmpty);
Future<void> cameraAction(SettingsApplicationFixture f, String label) async {
  final target = find.descendant(
    of: find.byType(CameraPanel),
    matching: find.text(
      expectedUiText(f.window.context as BuildContext, label),
    ),
  );
  await f.tester.ensureVisible(target);
  await f.base.tap(target);
}

Future<void> rangeOpen(SettingsApplicationFixture f) =>
    f.base.until(() => find.byType(PreviewRangeDialog).evaluate().isNotEmpty);
Future<void> chooseSelection(SettingsApplicationFixture f) async {
  f.window.choosePlaybackScope(PlaybackScope.selection);
  await f.base.settle();
  expect(f.window.previewRange, isNotNull);
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'actual Focus toolbar create edit cancel remove history $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final before = f.editor.state.project;
        await f.base.tap(find.byKey(const ValueKey('focus-element-action')));
        await focusOpen(f);
        await cameraAction(f, 'Save movement');
        await f.base.until(
          () =>
              find.byType(CameraPanel).evaluate().isEmpty &&
              !f.editor.state.busy,
        );
        expect(f.editor.state.scene.cameras, isNotEmpty);
        final effect = FocusEffect.of(f.editor.state.scene.cameras.first)!;
        expect(effect.targetId, 'focus-target');
        final created = f.editor.state.project;
        f.editor.undo();
        expect(f.editor.state.project, same(before));
        f.editor.redo();
        expect(f.editor.state.project, same(created));
        f.editor.select('focus-target');
        await f.base.settle();
        await f.base.tap(find.byKey(const ValueKey('focus-element-action')));
        await focusOpen(f);
        await cameraAction(f, 'Cancel');
        expect(f.editor.state.project, same(created));
        await f.base.tap(find.byKey(const ValueKey('focus-element-action')));
        await focusOpen(f);
        final hold = find.descendant(
          of: find.byType(CameraPanel),
          matching: find.byWidgetPredicate(
            (w) => w is TimingField && w.label == 'Focus hold (s)',
          ),
        );
        tester.widget<TimingField>(hold).onChanged(2.5);
        await f.base.settle();
        await cameraAction(f, 'Save movement');
        await f.base.until(
          () =>
              find.byType(CameraPanel).evaluate().isEmpty &&
              !f.editor.state.busy,
        );
        expect(
          FocusEffect.of(f.editor.state.scene.cameras.first)!.id,
          effect.id,
        );
        expect(FocusEffect.of(f.editor.state.scene.cameras.first)!.hold, 2.5);
        final edited = f.editor.state.project;
        await f.base.tap(find.byKey(const ValueKey('focus-element-action')));
        await focusOpen(f);
        await cameraAction(f, 'Delete movement');
        await f.base.until(
          () =>
              find.byType(CameraPanel).evaluate().isEmpty &&
              !f.editor.state.busy,
        );
        expect(f.editor.state.scene.cameras, isEmpty);
        f.editor.undo();
        expect(f.editor.state.project, same(edited));
        expect(tester.takeException(), isNull);
      },
    );

    for (final change in [
      'unrelated-project-edit',
      'different-project',
      'equivalent-project-reload',
    ]) {
      testWidgets(
        'editFocus rejects changed project identity $change $locale',
        (tester) async {
          final f = await retainedFixture(tester, locale);
          final captured = f.editor.state.project;
          final Future<Scene?> pending = f.window.editFocus(
            f.editor.state.scene,
            [target(f).id],
          );
          await focusOpen(f);
          if (change == 'unrelated-project-edit') {
            f.editor.change(captured.copyWith(title: 'Unrelated title'));
          } else if (change == 'different-project') {
            f.editor.load(DoodleProject(scenes: [Scene(id: 'different')]));
          } else {
            f.editor.load(captured.copyWith());
          }
          await f.base.settle();
          final current = f.editor.state.project;
          await cameraAction(f, 'Save movement');
          expect(await pending, isNull);
          expect(f.editor.state.project, same(current));
          expect(tester.takeException(), isNull);
        },
      );
    }
    testWidgets(
      'editFocus permits reload of identical project object $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final captured = f.editor.state.project;
        final Future<Scene?> pending = f.window.editFocus(
          f.editor.state.scene,
          [target(f).id],
        );
        await focusOpen(f);
        f.editor.load(captured);
        await f.base.settle();
        await cameraAction(f, 'Save movement');
        final result = await pending;
        expect(result, isNotNull);
        expect(result!.cameras, isNotEmpty);
        expect(f.editor.state.project, same(captured));
        // editFocus prepares a Scene only; its caller decides whether to apply.
        expect(f.editor.state.scene.cameras, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'editFocus rejects changed scene with unchanged project $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final captured = f.editor.state.project;
        final Future<Scene?> pending = f.window.editFocus(
          f.editor.state.scene,
          [target(f).id],
        );
        await focusOpen(f);
        f.editor.selectScene(1);
        await f.base.settle();
        await cameraAction(f, 'Save movement');
        expect(await pending, isNull);
        expect(f.editor.state.project, same(captured));
        expect(f.editor.state.scene.id, 'other-scene');
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'focusSelectedElement rejects zero and hidden targets $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        for (final selection in [const <String>[]]) {
          f.editor.select(null);
          for (final id in selection) {
            f.editor.select(id, additive: true);
          }
          await expectLater(
            f.window.focusSelectedElement(),
            throwsA(
              isA<FormatException>().having(
                (e) => e.message,
                'message',
                'Select at least one visible element.',
              ),
            ),
          );
          expect(find.byType(CameraPanel), findsNothing);
        }
        f.editor.updateGraphic(target(f).copyWith(visible: false));
        f.editor.select('focus-target');
        await f.base.settle();
        await expectLater(
          f.window.focusSelectedElement(),
          throwsFormatException,
        );
        expect(find.byType(CameraPanel), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'existing focus edits an unsaved camera settings copy $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final source = f.editor.state.scene;
        final moves = const FocusEffect(
          id: 'saved',
          targetId: 'focus-target',
          start: 11,
        ).compile(source, f.editor.state.project.settings);
        final local = source.copyWith(cameras: moves);
        final Future<Scene?> pending = f.window.editCameraEffect(
          local,
          moves.first,
        );
        await focusOpen(f);
        await cameraAction(f, 'Save movement');
        final updated = await pending;
        expect(updated, isNotNull);
        expect(
          updated!.cameras.map((m) => m.toJson()).toList(),
          moves.map((m) => m.toJson()).toList(),
        );
        expect(f.editor.state.scene, same(source));
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('multiple selection uses last compiled completion $locale', (
      tester,
    ) async {
      final f = await retainedFixture(tester, locale);
      f.editor.select('other-target', additive: true);
      await f.base.settle();
      await f.base.tap(find.byKey(const ValueKey('focus-element-action')));
      await focusOpen(f);
      await cameraAction(f, 'Save movement');
      await f.base.until(
        () =>
            find.byType(CameraPanel).evaluate().isEmpty && !f.editor.state.busy,
      );
      final effect = FocusEffect.of(f.editor.state.scene.cameras.first)!;
      expect(effect.targetIds, ['focus-target', 'other-target']);
      expect(effect.start, 11);
      f.editor.undo();
      expect(f.editor.state.scene.cameras, isEmpty);
      f.editor.redo();
      expect(
        FocusEffect.of(f.editor.state.scene.cameras.first)!.targetIds,
        effect.targetIds,
      );
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'deleted targets remain editable with refresh disabled $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final scene = f.editor.state.scene;
        final moves = const FocusEffect(
          id: 'existing',
          targetId: 'focus-target',
          start: 10,
        ).compile(scene, f.editor.state.project.settings);
        f.editor.replaceScene(scene.copyWith(graphics: [], cameras: moves));
        await f.base.until(() => !f.editor.state.busy);
        final before = f.editor.state.project;
        final Future<Scene?> pending = f.window.editCameraEffect(
          f.editor.state.scene,
          moves.first,
        );
        await focusOpen(f);
        final refresh = tester.widget<OutlinedButton>(
          find.descendant(
            of: find.byKey(const ValueKey('focus-refresh-framing')),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(refresh.onPressed, isNull);
        await cameraAction(f, 'Cancel');
        expect(await pending, isNull);
        expect(f.editor.state.project, same(before));
        expect(f.editor.state.scene.cameras, moves);
        final Future<Scene?> removal = f.window.editCameraEffect(
          f.editor.state.scene,
          moves.first,
        );
        await focusOpen(f);
        await cameraAction(f, 'Preview movement');
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
        await cameraAction(f, 'Delete movement');
        expect((await removal)!.cameras, isEmpty);
        expect(f.editor.state.project, same(before));
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'open Focus dialog no-Apply unmount preserves project $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final before = f.editor.state.project;
        final Future<Scene?> pending = f.window.editFocus(
          f.editor.state.scene,
          [target(f).id],
        );
        final errors = <Object>[];
        pending.then<void>(
          (_) {},
          onError: (Object e, StackTrace _) {
            errors.add(e);
          },
        );
        await focusOpen(f);
        await tester.pumpWidget(const SizedBox());
        await f.base.settle();
        expect(f.editor.isClosed, isTrue);
        expect(f.editor.state.project, same(before));
        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'actual Adjust preview range applies/cancels and resumes $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        final before = f.editor.state.project;
        await chooseSelection(f);
        final initial = f.window.playbackScope.state;
        final adjust = find.widgetWithText(
          TextButton,
          expectedUiText(
            f.window.context as BuildContext,
            'Adjust preview range',
          ),
        );
        // Root real TimelineRangeControls callback opens the real handler.
        await tester.ensureVisible(adjust);
        await f.base.tap(adjust);
        await rangeOpen(f);
        final fields = find.descendant(
          of: find.byType(PreviewRangeDialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(fields.at(0), '.5');
        await tester.enterText(fields.at(1), '4');
        await f.action('Preview');
        expect(f.window.previewRange.start, .5);
        expect(f.window.previewRange.end, 4);
        expect(f.window.time, .5);
        expect(f.editor.state.project, same(before));
        await tester.runAsync(() => f.window.startPreview() as Future<void>);
        await f.base.settle();
        expect(f.window.playing, isTrue);
        final scope = f.window.playbackScope.state;
        final Future<void> cancel = f.window.adjustPreviewRange();
        await rangeOpen(f);
        expect(f.window.playing, isFalse);
        await f.action('Cancel');
        await cancel;
        expect(f.window.playing, isTrue);
        expect(f.window.playbackScope.state, scope);
        expect(f.editor.state.project, same(before));
        expect(initial.mode, PlaybackScope.selection);
        f.window.stop();
        await f.base.settle();
        expect(tester.takeException(), isNull);
      },
    );
    for (final change in ['plan', 'scope']) {
      testWidgets('range rejects changed $change and does not resume $locale', (
        tester,
      ) async {
        final f = await retainedFixture(tester, locale);
        await chooseSelection(f);
        await tester.runAsync(() => f.window.startPreview() as Future<void>);
        await f.base.settle();
        expect(f.window.playing, isTrue);
        final plan = f.editor.state.plan;
        final Future<void> pending = f.window.adjustPreviewRange();
        await rangeOpen(f);
        expect(f.window.playing, isFalse);
        if (change == 'plan') {
          f.editor.change(
            f.editor.state.project.copyWith(
              title: 'Unrelated title changes plan identity',
            ),
          );
          await f.base.until(
            () => !f.editor.state.busy && !identical(f.editor.state.plan, plan),
          );
        } else {
          f.window.playbackScope.setLoop(true);
          await f.base.settle();
        }
        final currentScope = f.window.playbackScope.state;
        final fields = find.descendant(
          of: find.byType(PreviewRangeDialog),
          matching: find.byType(TextFormField),
        );
        await tester.enterText(fields.at(0), '1');
        await f.action('Preview');
        await pending;
        expect(f.window.playing, isFalse);
        expect(f.window.playbackScope.state, currentScope);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets('range ineligible mode returns without dialog $locale', (
      tester,
    ) async {
      final f = await retainedFixture(tester, locale);
      final before = f.editor.state.project;
      final scope = f.window.playbackScope.state;
      await f.window.adjustPreviewRange();
      expect(find.byType(PreviewRangeDialog), findsNothing);
      expect(f.window.playbackScope.state, scope);
      expect(f.editor.state.project, same(before));
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'open preview-range no-Apply unmount preserves project $locale',
      (tester) async {
        final f = await retainedFixture(tester, locale);
        await chooseSelection(f);
        final before = f.editor.state.project;
        final Future<void> pending = f.window.adjustPreviewRange();
        final errors = <Object>[];
        pending.then<void>(
          (_) {},
          onError: (Object e, StackTrace _) {
            errors.add(e);
          },
        );
        await rangeOpen(f);
        await tester.pumpWidget(const SizedBox());
        await f.base.settle();
        expect(f.editor.isClosed, isTrue);
        expect(f.editor.state.project, same(before));
        expect(errors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

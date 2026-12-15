import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(LibrarySidebarFixture.fonts);

  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets(
      'loaded board surround follows palette without changing artwork $mode',
      (tester) async {
        final fixture = await LibrarySidebarFixture.open(tester, theme: mode);
        final dynamic window = fixture.window;
        final context = tester.element(find.byType(EditorWindow));
        final appearance = context.read<AppearanceCubit>();
        await appearance.setMode(mode);
        await fixture.settle();
        final project = fixture.editor.state.project;
        final plan = fixture.editor.state.plan!;
        final editor = window.editor;
        final art = window.art;
        final audio = window.audio;
        final scope = window.playbackScope;
        final transform = window.transform;
        final undo = fixture.editor.canUndo;
        final redo = fixture.editor.canRedo;

        Future<List<int>> pixels(double time, bool preview) async =>
            (await tester.runAsync(() async {
              final recorder = ui.PictureRecorder();
              DoodleRenderer(window.art).paintProject(
                ui.Canvas(recorder),
                const ui.Size(320, 180),
                plan,
                time,
                hideHand: true,
                usePreviewCache: preview,
              );
              final picture = recorder.endRecording();
              final image = await picture.toImage(320, 180);
              try {
                return (await image.toByteData())!.buffer
                    .asUint8List()
                    .toList();
              } finally {
                image.dispose();
                picture.dispose();
              }
            }))!;
        final intermediate = await pixels(plan.duration / 2, true);
        final complete = await pixels(plan.duration, true);
        for (final palette in [
          AppearancePalette.reference,
          AppearancePalette.classic,
          AppearancePalette.reference,
        ]) {
          await appearance.setPalette(palette);
          await fixture.settle();
          final surround = find
              .ancestor(
                of: find.byType(InteractiveViewer),
                matching: find.byType(ColoredBox),
              )
              .first;
          expect(surround, findsOneWidget);
          expect(
            tester.widget<ColoredBox>(surround).color,
            palette == AppearancePalette.classic
                ? const Color(0xff808080)
                : mode == ThemeMode.dark
                ? EditorThemeTokens.background
                : ReferenceThemeTokens.lightBackground,
          );
          expect(fixture.editor.state.project, same(project));
          expect(fixture.editor.state.plan, same(plan));
          expect(window.editor, same(editor));
          expect(window.art, same(art));
          expect(window.audio, same(audio));
          expect(window.playbackScope, same(scope));
          expect(window.transform, same(transform));
          expect(fixture.editor.canUndo, undo);
          expect(fixture.editor.canRedo, redo);
          expect(await pixels(plan.duration / 2, true), intermediate);
          expect(await pixels(plan.duration, true), complete);
          expect(await pixels(plan.duration, false), complete);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/application/editor_cubit.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/features/drawing/drawing_stroke.dart';
import 'package:mbsketch/features/timeline_view/playback_scope_cubit.dart';
import 'package:mbsketch/presentation/editor_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'preview_start_widget_test.dart'
    show DelayedPausePlatform, SilentAudioGlobal;

void main() {
  setUp(() => rootBundle.clear());
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'editor emissions preserve playback/scope/drawing lifecycle $locale',
      (tester) async {
        final previousPrefs = SharedPreferencesAsyncPlatform.instance;
        final previousAudio = AudioplayersPlatformInterface.instance;
        final previousGlobal = GlobalAudioplayersPlatformInterface.instance;
        final audio = DelayedPausePlatform();
        AudioplayersPlatformInterface.instance = audio;
        GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
        final project = DoodleProject(
          id: 'reconcile-qa',
          title: 'Reconciliation QA',
          scenes: [
            for (var i = 0; i < 2; i++)
              Scene(
                id: 'scene-$i',
                holdDuration: 1,
                graphics: [
                  for (var j = 0; j < 2; j++)
                    Graphic(
                      id: 'g-$i-$j',
                      name: 'QA $i $j',
                      width: 100,
                      height: 80,
                      duration: 2,
                      svg: '<svg width="100" height="80"><path d="M10 10L90 70" stroke="blue" fill="none"/></svg>',
                    ),
                ],
                cameras: [CameraMove(id: 'camera-$i', start: 0, end: 2)],
              ),
          ],
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'mbsketch.language': locale,
              'opendoodler.recent': jsonEncode([project.toJson()]),
            });
        tester.view.physicalSize = const Size(1360, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = previousPrefs;
          AudioplayersPlatformInterface.instance = previousAudio;
          GlobalAudioplayersPlatformInterface.instance = previousGlobal;
        });
        await tester.pumpWidget(const OpenDoodlerApp());
        final dynamic window = tester.state(find.byType(EditorWindow));
        final EditorCubit editor = window.editor;
        final PlaybackScopeCubit scope = window.playbackScope;
        final drawing = window.drawing;
        final art = window.art;
        final renderer = window.renderer;
        final ticker = window.ticker;
        Future<void> settle() async {
          await tester.runAsync(() async {
            for (var i = 0; i < 200; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              // Only startup needs clock advancement; preserve the operation's
              // existing drain/gesture/playback timing once the UI is ready.
              await tester.pump(
                window.ready == true
                    ? Duration.zero
                    : const Duration(milliseconds: 10),
              );
              if (i >= 10 && window.ready == true && !editor.state.busy) break;
            }
          });
          await tester.pump();
        }

        await settle();
        await tester.ensureVisible(find.text(project.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(project.title));
        await settle();
        window.audio.musicPlayer;
        await settle();
        final encoded = editor.state.project.encode();
        Future<void> pausedPreview(double time) async {
          final pending = window.startPreview() as Future<void>;
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () async => await pending.timeout(const Duration(seconds: 3)),
          );
          await tester.pump();
          expect(window.playing, true);
          window.togglePlay();
          await tester.pump();
          window.seek(time);
          await tester.pump();
          expect(window.preview, true);
          expect(window.playing, false);
          expect(window.time, time);
        }

        scope.setLoop(true);
        await pausedPreview(1.25);
        editor.select('g-0-0');
        await tester.pump();
        expect(
          window.preview,
          true,
        ); // Project playback permits same-scene selection.
        expect(window.time, 1.25);
        expect(scope.state.loop, true);
        drawing.choose(DrawingTool.select, moveOnly: true);
        editor.rebuild();
        await settle();
        expect(
          drawing.state.moveOnly,
          true,
        ); // Same context does not cancel move-only.
        editor.select('g-0-1');
        await tester.pump();
        expect(drawing.state.moveOnly, false);
        expect(window.preview, true);
        expect(editor.state.project.encode(), encoded);
        editor.selectScene(1);
        await tester.pump();
        expect(
          window.preview,
          false,
        ); // Even project preview stops on scene change.
        expect(window.time, 1.25); // Same project keeps current time.
        expect(scope.state.mode, PlaybackScope.project);
        window.choosePlaybackScope(PlaybackScope.scene);
        await pausedPreview(6);
        drawing.choose(DrawingTool.select, moveOnly: true);
        editor.selectScene(0);
        await tester.pump();
        expect(window.preview, false);
        expect(window.time, 6);
        expect(scope.state.sceneId, 'scene-0');
        expect(scope.state.mode, PlaybackScope.scene);
        expect(drawing.state.moveOnly, false);
        editor.select('g-0-0');
        await tester.pump();
        window.choosePlaybackScope(PlaybackScope.selection);
        await pausedPreview(.5);
        editor.select('g-0-1');
        await tester.pump();
        expect(window.preview, false);
        expect(window.time, .5);
        expect(scope.state.ids, {'g-0-1'});
        expect(scope.state.loop, true);
        // Camera target remains camera across same-scene selection changes.
        scope.chooseClip(
          PlaybackTarget.camera,
          'scene-0',
          cameraId: 'camera-0',
        );
        await pausedPreview(.5);
        editor.select('g-0-0');
        await tester.pump();
        expect(window.preview, false);
        expect(scope.state.target, PlaybackTarget.camera);
        expect(scope.state.cameraId, 'camera-0');
        window.choosePlaybackScope(PlaybackScope.project);
        await pausedPreview(1.25);
        editor.change(editor.state.project.copyWith(title: 'Changed title'));
        await tester.pump();
        expect(window.preview, false);
        expect(
          window.time,
          1.25,
        ); // Content revision stops without resetting time.
        await settle();
        await pausedPreview(1.25);
        drawing.choose(DrawingTool.select, moveOnly: true);
        editor.load(DoodleProject(id: 'replacement', scenes: project.scenes));
        await tester.pump();
        expect(window.preview, false);
        expect(window.time, 0); // Project-ID transition resets time.
        expect(drawing.state.moveOnly, false);
        await settle();
        expect(scope.state.mode, PlaybackScope.project);
        expect(
          scope.state.loop,
          false,
        ); // Existing Cubit project-load reset policy.
        expect(window.art, same(art));
        expect(window.renderer, same(renderer));
        expect(window.ticker, same(ticker));
        expect(window.editor, same(editor));
        expect(window.drawing, same(drawing));
        expect(window.playbackScope, same(scope));
        // Pending audio startup completion after listener/window disposal stays inert.
        audio.gate = Completer<void>();
        final pending = window.startPreview() as Future<void>;
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        audio.gate!.complete();
        await tester.runAsync(() async {
          await pending;
        });
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }
}

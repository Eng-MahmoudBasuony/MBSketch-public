import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

// Native pause boundary only; production AudioPlayback retains its queue/guards.
class DelayedPausePlatform extends AudioplayersPlatformInterface {
  Completer<void>? gate;
  int pauses = 0, disposed = 0;
  final events = <String, StreamController<AudioEvent>>{};
  @override
  Future<void> create(String id) async {
    events[id] = StreamController<AudioEvent>.broadcast();
  }

  @override
  Stream<AudioEvent> getEventStream(String id) => events[id]!.stream;
  @override
  Future<void> pause(String id) async {
    pauses++;
    await gate?.future;
  }

  @override
  Future<void> stop(String id) async {}
  @override
  Future<void> dispose(String id) async {
    disposed++;
    await events.remove(id)?.close();
  }

  @override
  Future<int?> getCurrentPosition(String id) async => 0;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class SilentAudioGlobal extends GlobalAudioplayersPlatformInterface {
  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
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
    testWidgets('preview startup and delayed invalidation $locale', (
      tester,
    ) async {
      rootBundle.clear();
      final oldPrefs = SharedPreferencesAsyncPlatform.instance;
      final oldAudio = AudioplayersPlatformInterface.instance;
      final oldGlobal = GlobalAudioplayersPlatformInterface.instance;
      GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
      final audio = DelayedPausePlatform();
      AudioplayersPlatformInterface.instance = audio;
      tester.view.physicalSize = const Size(1360, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        SharedPreferencesAsyncPlatform.instance = oldPrefs;
        AudioplayersPlatformInterface.instance = oldAudio;
        GlobalAudioplayersPlatformInterface.instance = oldGlobal;
      });
      final project = DoodleProject(
        id: 'preview-qa',
        title: 'Preview startup QA',
        scenes: [
          for (var i = 0; i < 2; i++)
            Scene(
              id: 'scene-$i',
              holdDuration: 2,
              graphics: [
                Graphic(
                  id: 'target-$i',
                  x: 280,
                  y: 180,
                  width: 100,
                  height: 80,
                  duration: 3,
                  svg: '<svg width="100" height="80"><path d="M10 10L90 70" stroke="blue" fill="none" stroke-width="4"/></svg>',
                ),
              ],
            ),
        ],
      );
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'opendoodler.recent': jsonEncode([project.toJson()]),
            'mbsketch.language': locale,
          });
      final shot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: shot, child: const MBSketchApp()),
      );
      Future<void> settle() async {
        await (() async {
          for (var i = 0; i < 10; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pump();
          }
        })();
        await tester.pump();
      }

      await (() async {
        for (
          var i = 0;
          i < 120 && find.text(project.title).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
      })();
      await tester.ensureVisible(find.text(project.title));
      await tester.pumpAndSettle();
      await tester.tap(find.text(project.title));
      await settle();
      final dynamic window = tester.state(find.byType(EditorWindow));
      final editor = window.editor;
      final source = editor.state.project.encode();
      // Initialize an otherwise silent native player to control pause completion.
      window.audio.musicPlayer;
      await settle();
      Future<void> capture(String name) async {
        final directory = Platform.environment['MBSKETCH_PREVIEW_REVIEW_DIR'];
        if (directory == null) return;
        await tester.runAsync(() async {
          final image =
              await (shot.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          try {
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$directory/$locale-$name.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }

      // Existing UI button, clock and local rebuild boundaries.
      await tester.tap(find.byKey(const ValueKey('timeline-play')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(window.playing, true);
      window.togglePlay();
      await tester.pump();
      expect(window.playing, false);
      window.seek(1.25);
      await tester.pump();
      expect(window.time, 1.25);
      await capture('paused');
      window.stop();
      await tester.pump();
      await capture('stopped');
      Future<void> delayed(String cause) async {
        audio.gate = Completer<void>();
        final count = audio.pauses;
        final pending = window.startPreview() as Future<void>;
        await tester.pump();
        expect(audio.pauses, greaterThan(count));
        expect(window.playing, false);
        switch (cause) {
          case 'stop':
            window.stop();
          case 'scope':
            window.choosePlaybackScope(PlaybackScope.scene);
          case 'scene':
            editor.selectScene(1);
          case 'selection':
            // Project scope intentionally permits same-scene selection changes.
            editor.select('target-0');
          case 'project':
            editor.load(
              DoodleProject(id: 'new-preview-qa', scenes: project.scenes),
            );
          case 'edit':
            editor.change(editor.state.project.copyWith(title: 'changed'));
        }
        await tester.pump();
        audio.gate!.complete();
        audio.gate = null;
        await tester.runAsync(() async => await pending);
        await tester.pump();
        expect(window.playing, cause == 'selection');
        window.stop();
        editor.load(project);
        await settle();
      }

      for (final cause in [
        'stop',
        'scope',
        'scene',
        'selection',
        'project',
        'edit',
      ]) {
        await delayed(cause);
      }
      // Latest startup wins; stop also cancels an outstanding startup.
      audio.gate = Completer<void>();
      final older = window.startPreview() as Future<void>;
      final latest = window.startPreview() as Future<void>;
      await tester.pump();
      audio.gate!.complete();
      audio.gate = null;
      await tester.runAsync(() async => await Future.wait([older, latest]));
      expect(window.playing, true);
      window.stop();
      expect(editor.state.project.encode(), source);
      audio.gate = Completer<void>();
      final closing = window.startPreview() as Future<void>;
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      audio.gate!.complete();
      audio.gate = null;
      await tester.runAsync(() async => await closing);
      await settle();
      expect(audio.disposed, 1);
      expect(tester.takeException(), isNull);
    });
  }
}

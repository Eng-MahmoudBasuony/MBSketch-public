import 'support/legacy_demo_project.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_view.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class FailingTemplatesPreferences extends InMemorySharedPreferencesAsync {
  FailingTemplatesPreferences() : super.empty();
  int templateReads = 0;
  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) {
    if (key == 'opendoodler.templates' && ++templateReads == 1) {
      throw StateError('QA library templates read failed once');
    }
    return super.getString(key, options);
  }
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 500 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(
    done(),
    isTrue,
    reason: 'Consumer did not reach expected bounded startup state',
  );
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real startup hides tools, fails visibly and retries without replacing owners',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      rootBundle.clear();
      final messenger = tester.binding.defaultBinaryMessenger;
      var fail = true;
      final gate = Completer<ByteData?>();
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/library/catalog.json' && fail) return gate.future;
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(
          const MBSketchApp(demoProjectBuilder: legacyDemoProject),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        final editor = window.editor, art = window.art, audio = window.audio;
        expect(find.byType(StartupView), findsOneWidget);
        expect(find.text('New Project'), findsNothing);
        gate.complete(null);
        for (
          var i = 0;
          i < 20 && window.startup.state.status != StartupStatus.failed;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(window.ready, false);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('New Project'), findsNothing);
        fail = false;
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await (() async {
          for (var i = 0; i < 500 && !window.ready; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 10));
          }
        })();
        await tester.pumpAndSettle();
        expect(window.ready, true);
        expect(find.byType(StartupView), findsNothing);
        expect(find.text('New Project'), findsWidgets);
        expect(identical(editor, window.editor), true);
        expect(identical(art, window.art), true);
        expect(identical(audio, window.audio), true);
        expect(
          identical(
            window.editor.state.plan.project,
            window.editor.state.project,
          ),
          true,
        );
        expect(window.editor.canUndo, false);
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.isCompleted) gate.complete(null);
        await tester.pumpWidget(const SizedBox());
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );

  test(
    'partial hand retry reuses decoded images and owner disposes them',
    () async {
      rootBundle.clear();
      final store = ArtworkStore();
      final messenger = binding.defaultBinaryMessenger;
      var fail = true, firstReads = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/hands/Light-Skin.png') firstReads++;
        if (path == 'assets/hands/Dark-Skin.png' && fail) {
          return Future.value(null);
        }
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await (() async {
          await expectLater(store.loadHands(), throwsA(isA<FlutterError>()));
          final first = store.hands[0]!;
          expect(firstReads, 1);
          fail = false;
          await store.loadHands();
          expect(identical(first, store.hands[0]), true);
          expect(firstReads, 1);
          final count = store.hands.length;
          await store.loadHands();
          expect(store.hands.length, count);
          expect(identical(first, store.hands[0]), true);
          await store.dispose();
          expect(first.debugDisposed, true);
        })();
      } finally {
        await store.dispose();
        messenger.setMockMessageHandler('flutter/assets', null);
        rootBundle.clear();
      }
    },
  );

  testWidgets(
    'real library-phase failure retries once without reloading hands or listeners',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final prefs = FailingTemplatesPreferences();
      SharedPreferencesAsyncPlatform.instance = prefs;
      rootBundle.clear();
      final messenger = tester.binding.defaultBinaryMessenger;
      var lightReads = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/hands/Light-Skin.png') lightReads++;
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(
          const MBSketchApp(demoProjectBuilder: legacyDemoProject),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        final art = window.art,
            editor = window.editor,
            library = window.libraryCubit;
        await pumpUntil(
          tester,
          () => window.startup.state.status == StartupStatus.failed,
        );
        expect(window.startup.state.stage, StartupStage.library);
        expect(window.ready, false);
        expect(window.librarySubscription, isNull);
        expect(window.subscription, isNull);
        expect(find.text('New Project'), findsNothing);
        final hand = art.hands[0];
        expect(hand, isNotNull);
        expect(lightReads, 1);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await pumpUntil(tester, () => window.ready == true);
        expect(prefs.templateReads, 2);
        expect(lightReads, 1);
        expect(art.hands[0], same(hand));
        expect(window.art, same(art));
        expect(window.editor, same(editor));
        expect(window.libraryCubit, same(library));
        final libraryListener = window.librarySubscription,
            editorListener = window.subscription;
        expect(libraryListener, isNotNull);
        expect(editorListener, isNotNull);
        await window.initialize();
        await tester.pump();
        expect(window.librarySubscription, same(libraryListener));
        expect(window.subscription, same(editorListener));
        expect(prefs.templateReads, 2);
        expect(lightReads, 1);
        expect(window.editor.canUndo, false);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );

  testWidgets(
    'showDemo waits for real SVG and current plan before exposing controls',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      rootBundle.clear();
      final messenger = tester.binding.defaultBinaryMessenger;
      final svgGate = Completer<ByteData?>(), fontGate = Completer<ByteData?>();
      ByteData? svgMessage, fontMessage;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/library/peep-43.svg') {
          svgMessage = message;
          return svgGate.future;
        }
        if (path == 'assets/fonts/NotoSans-Regular.ttf') {
          fontMessage = message;
          return fontGate.future;
        }
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(
          const MBSketchApp(
            demoProjectBuilder: legacyDemoProject,
            showDemo: true,
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await pumpUntil(tester, () => svgMessage != null);
        expect(window.startup.state.stage, StartupStage.editor);
        expect(window.ready, false);
        expect(find.byType(StartupView), findsOneWidget);
        expect(find.text('New Project'), findsNothing);
        svgGate.complete(
          await tester.runAsync<ByteData?>(
            () async =>
                await messenger.delegate.send('flutter/assets', svgMessage),
          ),
        );
        await pumpUntil(tester, () => fontMessage != null);
        expect(window.editor.state.busy, true);
        expect(window.ready, false);
        expect(window.editor.state.plan, isNull);
        expect(find.text('New Project'), findsNothing);
        fontGate.complete(
          await tester.runAsync<ByteData?>(
            () async =>
                await messenger.delegate.send('flutter/assets', fontMessage),
          ),
        );
        await pumpUntil(tester, () => window.ready == true);
        expect(window.editor.state.busy, false);
        expect(window.editor.state.error, isNull);
        expect(
          window.editor.state.plan.project,
          same(window.editor.state.project),
        );
        expect(window.editor.state.scene.graphics.length, 2);
        expect(window.editor.canUndo, false);
        // Readiness is required, and the explicitly requested short opening
        // cycle must also complete before exposing the ready destination.
        await tester.pump();
        await tester.pump(StartupIllustrationGeometry.duration);
        await tester.pump();
        expect(window.intro.state.transitioned, true);
        expect(find.byType(StartupView), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        if (!svgGate.isCompleted) svgGate.complete(null);
        if (!fontGate.isCompleted) fontGate.complete(null);
        await tester.pumpWidget(const SizedBox());
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );

  testWidgets(
    'real demo asset failure remains unready and retries current plan',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      rootBundle.clear();
      final messenger = tester.binding.defaultBinaryMessenger;
      var svgReads = 0, lightReads = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/hands/Light-Skin.png') lightReads++;
        if (path == 'assets/library/peep-43.svg' && ++svgReads == 1) {
          return Future.value(null);
        }
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(
          const MBSketchApp(
            demoProjectBuilder: legacyDemoProject,
            showDemo: true,
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await pumpUntil(
          tester,
          () => window.startup.state.status == StartupStatus.failed,
        );
        expect(window.startup.state.stage, StartupStage.editor);
        expect(window.ready, false);
        expect(window.launched, false);
        expect(window.subscription, isNull);
        final libraryListener = window.librarySubscription,
            hand = window.art.hands[0],
            editor = window.editor;
        expect(libraryListener, isNotNull);
        expect(find.text('New Project'), findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await pumpUntil(tester, () => window.ready == true);
        expect(svgReads, 2);
        expect(lightReads, 1);
        expect(window.art.hands[0], same(hand));
        expect(window.editor, same(editor));
        expect(window.librarySubscription, same(libraryListener));
        expect(window.subscription, isNotNull);
        expect(
          window.editor.state.plan.project,
          same(window.editor.state.project),
        );
        expect(window.editor.state.scene.graphics.length, 2);
        expect(window.editor.canUndo, false);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );
}

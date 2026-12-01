import 'support/legacy_demo_project.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class RecoveryRecordingPreferences
    extends InMemorySharedPreferencesAsync {
  RecoveryRecordingPreferences() : super.empty();
  final recoveryWrites = <String>[];
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (key == 'opendoodler.recovery') recoveryWrites.add(value);
    return super.setString(key, value, options);
  }
}

Future<void> waitFor(
  WidgetTester tester,
  bool Function() ready, {
  bool advanceStartupClock = true,
}) async {
  for (var i = 0; i < 500 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(
      advanceStartupClock ? const Duration(milliseconds: 10) : Duration.zero,
    );
  }
  expect(
    ready(),
    isTrue,
    reason: 'Real consumer did not reach expected bounded state',
  );
}

void main() {
  for (final scenario in [
    'untouched demo',
    'close before deadline',
    'default launcher',
  ]) {
    testWidgets('recovery $scenario retains established two second policy', (
      tester,
    ) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final prefs = RecoveryRecordingPreferences();
      SharedPreferencesAsyncPlatform.instance = prefs;
      rootBundle.clear();
      try {
        await tester.pumpWidget(
          MBSketchApp(
            demoProjectBuilder: legacyDemoProject,
            showDemo: scenario != 'default launcher',
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        await waitFor(
          tester,
          // Recovery's established debounce starts at preparation completion,
          // independently of the new one-shot presentation cycle. Preserve the
          // exact1s/2s oracle without consuming fake time waiting for UI entry.
          () => window.startup.state.ready == true && !window.editor.state.busy,
          advanceStartupClock: false,
        );
        final DoodleProject project = window.editor.state.project;
        expect(window.editor.canUndo, false);
        expect(prefs.recoveryWrites, isEmpty);
        await tester.pump(const Duration(seconds: 1));
        expect(prefs.recoveryWrites, isEmpty);
        if (scenario == 'close before deadline') {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 2));
          expect(prefs.recoveryWrites, isEmpty);
        } else if (scenario == 'default launcher') {
          expect(window.launched, false);
          await tester.pump(const Duration(seconds: 3));
          expect(prefs.recoveryWrites, isEmpty);
        } else {
          await tester.pump(const Duration(seconds: 1));
          expect(
            prefs.recoveryWrites,
            hasLength(1),
            reason: 'Untouched initial demo must receive its recovery snapshot',
          );
          expect(prefs.recoveryWrites.single, project.encode());
          final recovered = DoodleProject.decode(prefs.recoveryWrites.single);
          expect(recovered.id, project.id);
          expect(recovered.toJson(), project.toJson());
          window.editor.select(project.scenes.first.graphics.first.id);
          await tester.pump();
          expect(window.editor.state.project, same(project));
          await tester.pump(const Duration(seconds: 3));
          expect(
            prefs.recoveryWrites,
            hasLength(1),
            reason: 'Selection-only emission must not duplicate the initial snapshot',
          );
          expect(window.editor.canUndo, false);
        }
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    });
  }

  testWidgets(
    'demo font I/O failure retries real current plan without replacing project',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final prefs = RecoveryRecordingPreferences();
      SharedPreferencesAsyncPlatform.instance = prefs;
      rootBundle.clear();
      final messenger = tester.binding.defaultBinaryMessenger;
      var fontReads = 0;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/fonts/NotoSans-Regular.ttf' && ++fontReads == 1) {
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
        await waitFor(tester, () => find.text('Retry').evaluate().isNotEmpty);
        expect(window.ready, false);
        expect(window.editor.state.busy, false);
        expect(window.editor.state.error, isNotNull);
        expect(prefs.recoveryWrites, isEmpty);
        final DoodleProject project = window.editor.state.project;
        final editor = window.editor,
            art = window.art,
            firstHand = window.art.hands[0];
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await waitFor(tester, () => window.ready == true);
        expect(fontReads, 2);
        expect(window.editor, same(editor));
        expect(window.art, same(art));
        expect(window.art.hands[0], same(firstHand));
        expect(window.editor.state.project, same(project));
        expect(window.editor.state.error, isNull);
        expect(window.editor.state.plan.project, same(project));
        await tester.pump(const Duration(seconds: 2));
        expect(prefs.recoveryWrites, [project.encode()]);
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

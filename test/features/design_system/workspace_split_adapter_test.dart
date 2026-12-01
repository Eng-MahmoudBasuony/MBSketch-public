import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/workspace_split.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _DelayedPreferences extends InMemorySharedPreferencesAsync {
  _DelayedPreferences() : super.empty();
  final load = Completer<double?>();
  final writes = <double>[];
  final releases = <Completer<void>>[];

  @override
  Future<double?> getDouble(String key, SharedPreferencesOptions options) =>
      key == WorkspaceHeightCubit.preferenceKey
      ? load.future
      : super.getDouble(key, options);

  @override
  Future<bool> setDouble(
    String key,
    double value,
    SharedPreferencesOptions options,
  ) async {
    if (key == WorkspaceHeightCubit.preferenceKey) {
      writes.add(value);
      final release = Completer<void>();
      releases.add(release);
      await release.future;
    }
    return super.setDouble(key, value, options);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'local edit wins delayed restore and captured saves stay serialized',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final prefs = _DelayedPreferences();
      SharedPreferencesAsyncPlatform.instance = prefs;
      final heights = WorkspaceHeightCubit();
      try {
        expect(heights.state, 360);
        heights.resize(480);
        prefs.load.complete(700);
        await Future<void>.delayed(Duration.zero);
        expect(heights.state, 480);
        final first = heights.save();
        heights.resize(520);
        final second = heights.save();
        await Future<void>.delayed(Duration.zero);
        expect(prefs.writes, [480]);
        prefs.releases.single.complete();
        await first;
        await Future<void>.delayed(Duration.zero);
        expect(prefs.writes, [480, 520]);
        prefs.releases.last.complete();
        await second;
        heights.resize(900);
        expect(heights.state, 800);
        heights.resize(100);
        expect(heights.state, 220);
      } finally {
        for (final release in prefs.releases) {
          if (!release.isCompleted) release.complete();
        }
        if (!prefs.load.isCompleted) prefs.load.complete(null);
        await heights.close();
        SharedPreferencesAsyncPlatform.instance = previous;
      }
    },
  );

  for (final config in [('en', 300.0), ('ar', 400.0)]) {
    testWidgets(
      'feature adapter retains localized controls and limits $config',
      (tester) async {
        final previous = SharedPreferencesAsyncPlatform.instance;
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final semantics = tester.ensureSemantics();
        await tester.binding.setSurfaceSize(const Size(800, 760));
        try {
          const bottom = ValueKey('timeline-content');
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(config.$1),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: WorkspaceSplit(
                  minTimelineHeight: config.$2,
                  canvas: const SizedBox.expand(),
                  timeline: const SizedBox.expand(key: bottom),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byKey(bottom)).height,
            config.$2 > 360 ? config.$2 : 360,
          );
          expect(
            find.bySemanticsLabel(
              config.$1 == 'ar' ? 'تغيير ارتفاع المسارات' : 'Resize timeline',
            ),
            findsOneWidget,
          );
          final divider = find.byKey(const ValueKey('timeline-divider'));
          await tester.tap(divider);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
          await tester.pump();
          final grown = tester.getSize(find.byKey(bottom)).height;
          expect(grown, config.$2 > 360 ? config.$2 + 24 : 384);
          await tester.drag(divider, const Offset(0, 600));
          await tester.pumpAndSettle();
          expect(tester.getSize(find.byKey(bottom)).height, config.$2);
          await tester.binding.setSurfaceSize(const Size(600, 500));
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byKey(bottom)).height,
            config.$2.clamp(220, 312),
          );
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          semantics.dispose();
          await tester.binding.setSurfaceSize(null);
          SharedPreferencesAsyncPlatform.instance = previous;
        }
      },
    );
  }
}

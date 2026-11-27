import 'support/legacy_demo_project.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/application/language_cubit.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/presentation/editor_app.dart';
import 'package:mbsketch/presentation/timeline_strip.dart';
import 'package:mbsketch/engine/renderer.dart';

class MemoryLanguage implements LanguageStore {
  String? code;
  bool fail = false;
  Completer<String?>? reading;
  @override
  Future<String?> read() => reading?.future ?? Future.value(code);
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('Storage unavailable');
    code = value;
  }
}

void main() {
  test('language is persisted independently with ordered writes and failure recovery', () async {
    final store = MemoryLanguage();
    final cubit = LanguageCubit(store);
    expect(cubit.state.code, 'en');
    await Future.wait([cubit.setLanguage('ar'), cubit.setLanguage('en')]);
    expect(store.code, 'en');
    store.fail = true;
    await expectLater(cubit.setLanguage('ar'), throwsStateError);
    expect(cubit.state.code, 'en');
    store.fail = false;
    await cubit.setLanguage('ar');
    final restored = LanguageCubit(store);
    await restored.load();
    expect(restored.state.code, 'ar');
    await restored.close();
    await cubit.close();
  });
  test('late load cannot overwrite a newer selection', () async {
    final store = MemoryLanguage()..reading = Completer<String?>();
    final cubit = LanguageCubit(store);
    final loading = cubit.load();
    await cubit.setLanguage('ar');
    store.reading!.complete('en');
    await loading;
    expect(cubit.state.code, 'ar');
    await cubit.close();
  });
  test('static localized text has Arabic dictionary entries', () {
    for (final file in Directory(
      'lib/presentation',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      for (final match in RegExp(
        r"LText\(\s*'([^'\n]*)'",
      ).allMatches(file.readAsStringSync())) {
        final key = match[1]!;
        if (key == 'MBSketch') continue;
        expect(
          arabicStrings.containsKey(key),
          isTrue,
          reason: 'Missing $key in ${file.path}',
        );
      }
    }
  });
  testWidgets(
    'Arabic mirrors interface but preserves timeline direction and project content',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      await tester.binding.setSurfaceSize(const Size(1360, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const MBSketchApp(
          demoProjectBuilder: legacyDemoProject,
          showDemo: true,
        ),
      );
      await (() async {
        for (
          var i = 0;
          i < 80 && find.text('Project Settings').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
      })();
      await tester.pumpAndSettle();
      expect(find.text('Project Settings'), findsOneWidget);
      ScenePainter painter() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<ScenePainter>()
          .first;
      final before = painter().plan.project.encode();
      await tester.tap(find.byTooltip('Tools'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is PopupMenuItem<String> && w.value == 'ar',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('إعدادات المشروع'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('إعدادات المشروع'))),
        TextDirection.rtl,
      );
      expect(
        Directionality.of(tester.element(find.byType(TimelineStrip))),
        TextDirection.ltr,
      );
      expect(painter().plan.project.encode(), before);
      await tester.tap(find.text('إعدادات المشروع'));
      await tester.pumpAndSettle();
      expect(find.text('خلفية اللوحة'), findsOneWidget);
      expect(find.text('الفيديو واللوحة'), findsOneWidget);
      expect(find.text('شفافة'), findsOneWidget);
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('أدوات'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is PopupMenuItem<String> && w.value == 'en',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Project Settings'), findsOneWidget);
      expect(painter().plan.project.encode(), before);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

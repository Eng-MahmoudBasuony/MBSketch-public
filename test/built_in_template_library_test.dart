import 'support/legacy_demo_project.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('template tab exposes every built-in template', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(1360, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MBSketchApp(demoProjectBuilder: legacyDemoProject, showDemo: true),
    );
    await (() async {
      for (
        var i = 0;
        i < 120 && find.text('Project Settings').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    })();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.dashboard_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.dashboard_outlined));
    await tester.pump(const Duration(milliseconds: 100));
    final libraryScroll = find.ancestor(
      of: find.byIcon(Icons.dashboard).first,
      matching: find.byType(Scrollable),
    );
    for (final name in BuiltInTemplates.names) {
      await tester.scrollUntilVisible(
        find.text(name),
        100,
        scrollable: libraryScroll,
      );
      expect(find.text(name), findsOneWidget, reason: '$name must be visible');
    }
    await tester.pumpWidget(const SizedBox());
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/features/appearance/application/language_cubit.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';

void main() {
  testWidgets('saved Arabic language loads with responsive launch controls', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await PreferencesLanguageStore().write('ar');
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MBSketchApp());
    await (() async {
      for (
        var i = 0;
        i < 60 && find.text('مشروع جديد').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    })();
    await tester.pumpAndSettle();
    expect(find.text('مشروع جديد'), findsOneWidget);
    expect(find.text('فتح مشروع'), findsOneWidget);
    expect(find.byTooltip('اللغة'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

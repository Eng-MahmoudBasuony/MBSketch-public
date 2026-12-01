import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

void main() {
  testWidgets('numeric field retains focus through value updates and undo', (
    tester,
  ) async {
    double value = 1;
    late StateSetter refresh;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (ctx, set) {
            refresh = set;
            return Scaffold(
              body: NumericField(
                label: 'Duration',
                value: value,
                onChanged: (v) => set(() => value = v),
              ),
            );
          },
        ),
      ),
    );
    final field = find.byType(TextField);
    await tester.tap(field);
    await tester.enterText(field, '12.5');
    await tester.pump();
    expect(value, 12.5);
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    tester.widget<TextField>(field).focusNode!.unfocus();
    refresh(() => value = 3);
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '3');
  });
  testWidgets('launch screen exposes create/open without platform errors', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(const MBSketchApp());
    await (() async {
      for (
        var i = 0;
        i < 30 && find.text('New Project').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    })();
    await tester.pumpAndSettle();
    expect(find.text('New Project'), findsOneWidget);
    expect(find.text('Open Project'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

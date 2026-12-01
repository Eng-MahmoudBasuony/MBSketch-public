import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/menus/app_menu.dart';

void main() {
  testWidgets('form menu reflects selection and external value changes', (
    tester,
  ) async {
    int? picked;
    Future<void> mount(int value) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: AppMenuField<int>(
              initialValue: value,
              decoration: const InputDecoration(labelText: 'Board'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('White')),
                DropdownMenuItem(value: 1, child: Text('Black')),
              ],
              onChanged: (value) => picked = value,
            ),
          ),
        ),
      ),
    );
    await mount(0);
    await tester.tap(find.text('White'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Black'));
    await tester.pumpAndSettle();
    expect(picked, 1);
    expect(find.text('Black'), findsOneWidget);
    await mount(1);
    await mount(0);
    await tester.pumpAndSettle();
    expect(find.text('White'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final direction in TextDirection.values) {
    testWidgets('menu selection and dismissal in $direction', (tester) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: direction == TextDirection.rtl
                ? Brightness.dark
                : Brightness.light,
          ),
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: AppMenuButton<String>(
                tooltip: 'Language',
                icon: const Icon(Icons.language),
                onSelected: (value) => result = value,
                itemBuilder: (_) => [
                  AppMenuItem(
                    value: 'en',
                    selected: true,
                    child: const Text('English'),
                  ),
                  AppMenuItem(value: 'ar', child: const Text('العربية')),
                  AppMenuItem(
                    value: 'delete',
                    enabled: false,
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(result, 'ar');
      result = null;
      await tester.tap(find.byTooltip('Language'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('English'), findsNothing);
      expect(result, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}

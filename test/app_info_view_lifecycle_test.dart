import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/presentation/release_history/release_history_page.dart';
import 'package:mbsketch/features/app_info/presentation/release_history/widgets/release_card.dart';

void main() {
  Widget app(Locale locale, AppInfoSnapshot snapshot) => MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ReleaseHistoryPage(info: snapshot),
  );

  testWidgets(
    'same prepared snapshot responds to locale change without reloading release data',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final snapshot = AppInfoSnapshot(
        installedVersion: const AppVersion(version: '1.2.3', buildNumber: '7'),
        releases: const [
          ReleaseEntry(
            version: '1.2.3',
            build: 7,
            english: ['English installed note'],
            arabic: ['ملاحظة الإصدار المثبت'],
          ),
        ],
      );
      await tester.pumpWidget(app(const Locale('en'), snapshot));
      await tester.pumpAndSettle();
      expect(find.text('English installed note'), findsOneWidget);
      expect(find.text('ملاحظة الإصدار المثبت'), findsNothing);
      await tester.pumpWidget(app(const Locale('ar'), snapshot));
      await tester.pumpAndSettle();
      expect(find.text('ملاحظة الإصدار المثبت'), findsOneWidget);
      expect(find.text('English installed note'), findsNothing);
      expect(
        tester.widget<ReleaseHistoryPage>(find.byType(ReleaseHistoryPage)).info,
        same(snapshot),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large archive builds only visible cards while scrolling', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final snapshot = AppInfoSnapshot(
      installedVersion: null,
      releases: List.generate(
        1500,
        (index) => ReleaseEntry(
          version: '0.0.$index',
          english: ['English note $index'],
          arabic: ['ملاحظة $index'],
        ),
      ),
    );
    await tester.pumpWidget(app(const Locale('en'), snapshot));
    await tester.pumpAndSettle();
    final before = tester
        .widgetList<ReleaseCard>(find.byType(ReleaseCard))
        .map((card) => card.entry)
        .toList();
    expect(before, isNotEmpty);
    expect(before.length, lessThan(30));
    expect(find.text('Version 0.0.1499'), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    final after = tester
        .widgetList<ReleaseCard>(find.byType(ReleaseCard))
        .map((card) => card.entry)
        .toList();
    expect(after.length, lessThan(30));
    expect(after.any((entry) => !before.contains(entry)), true);
    expect(snapshot.archive.length, 1500);
    expect(tester.takeException(), isNull);
  });
}

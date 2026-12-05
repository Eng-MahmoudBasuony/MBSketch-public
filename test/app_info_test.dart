import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';

import 'package:mbsketch/features/design_system/presentation/branding/brand_logo.dart';
import 'package:mbsketch/features/design_system/assets/brand_assets.dart';

void main() {
  final raw = jsonDecode(
    File('assets/releases/history.json').readAsStringSync(),
  ) as List;
  final releases = raw
      .map((e) => ReleaseEntry.fromJson(e as Map<String, dynamic>))
      .toList();
  test(
    'release catalog matches package and changelog without losing history',
    () {
      final version = RegExp(
        r'^version: (.+)$',
        multiLine: true,
      ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
      expect(version, '${releases.first.version}+${releases.first.build}');
      final changelog = File('CHANGELOG.md').readAsStringSync();
      expect(releases.map((e) => e.version).toSet().length, releases.length);
      for (final release in releases) {
        expect(release.arabic, isNotEmpty);
        expect(release.english, isNotEmpty);
        expect(changelog, contains('# ${release.version}\n'));
        for (final line in release.english) {
          expect(changelog, contains('- $line\n'));
        }
      }
      expect(releases.last.version, '0.1.1');
    },
  );
  for (final ar in [false, true]) {
    testWidgets('About and history work at narrow width, Arabic=$ar', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(ar ? 'ar' : 'en'),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: AppInfoPage(
            info: AppInfoSnapshot(
              releases: releases,
              installedVersion: AppVersion(
                version: releases.first.version,
                buildNumber: releases.first.build.toString(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BrandWordmark), findsOneWidget);
      final brandImage = tester.widget<Image>(
        find.descendant(
          of: find.byType(BrandWordmark),
          matching: find.byType(Image),
        ),
      );
      expect((brandImage.image as AssetImage).assetName, BrandAssets.wordmark);
      expect(find.textContaining('OpenDoodler'), findsNothing);
      final licenses = find.text(
        ar ? 'تراخيص المصادر المفتوحة' : 'Open-source licenses',
      );
      await tester.ensureVisible(licenses);
      await tester.pumpAndSettle();
      await tester.tap(licenses);
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      expect(
        find.textContaining(
          ar
              ? 'تظهر بعض الأصول المرفقة أيضًا'
              : 'Some bundled assets also appear',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('OpenDoodler'), findsOneWidget);
      expect(find.textContaining('AGPL-3.0'), findsOneWidget);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(LicensePage))).pop();
      await tester.pumpAndSettle();
      final link = find.text(ar ? 'ما الجديد' : 'What’s New');
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      final old = find.text(
        '${ar ? 'الإصدار' : 'Version'} ${releases[1].version}',
      );
      await tester.scrollUntilVisible(
        old,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(old);
      await tester.pumpAndSettle();
      await tester.tap(old);
      await tester.pumpAndSettle();
      expect(
        find.text(ar ? releases[1].arabic.first : releases[1].english.first),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

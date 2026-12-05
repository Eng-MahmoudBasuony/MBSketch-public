import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/data/app_info_repository_impl.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/presentation/release_history/release_history_page.dart';

class _HistoryBundle extends CachingAssetBundle {
  _HistoryBundle(this.content);
  final String content;

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    expect(key, AppInfoRepositoryImpl.releaseHistoryAsset);
    return content;
  }

  @override
  Future<ByteData> load(String key) => throw FlutterError('Unavailable asset');
}

class _MissingHistory extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) => throw FlutterError('Unavailable asset');
}

const _old = ReleaseEntry(
  version: '1.0.0',
  build: 10,
  english: ['Original release'],
  arabic: ['الإصدار الأصلي'],
);
const _new = ReleaseEntry(
  version: '2.0.0',
  build: 20,
  english: ['New release'],
  arabic: ['الإصدار الجديد'],
);

Widget _app({
  required String language,
  required AppVersion? installed,
  List<ReleaseEntry> releases = const [_new, _old],
  bool history = false,
}) => MaterialApp(
  locale: Locale(language),
  supportedLocales: const [Locale('en'), Locale('ar')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: history
      ? ReleaseHistoryPage(
          info: AppInfoSnapshot(
            releases: releases,
            installedVersion: installed,
          ),
        )
      : AppInfoPage(
          info: AppInfoSnapshot(
            releases: releases,
            installedVersion: installed,
          ),
        ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'installed identity comes from package metadata independently of catalog',
    () async {
      final repository = AppInfoRepositoryImpl(
        bundle: _HistoryBundle(
          '[{"version":"2.0.0","build":20,"en":["New"],"ar":["جديد"]}]',
        ),
        readPackageInfo: () async => PackageInfo(
          appName: 'MBSketch',
          packageName: 'example.mbsketch',
          version: '9.8.7',
          buildNumber: '987',
        ),
      );
      expect(
        (await repository.readInstalledVersion())!.fullVersion,
        '9.8.7+987',
      );
      expect((await repository.readReleaseHistory()).single.version, '2.0.0');
    },
  );

  test(
    'missing or malformed notes do not remove installed package identity',
    () async {
      for (final bundle in [
        _MissingHistory(),
        _HistoryBundle('{"unexpected":true}'),
        _HistoryBundle('[{"version":"2.0.0","en":[3],"ar":["جديد"]}]'),
      ]) {
        final repository = AppInfoRepositoryImpl(
          bundle: bundle,
          readPackageInfo: () async => PackageInfo(
            appName: 'MBSketch',
            packageName: 'example.mbsketch',
            version: '9.8.7',
            buildNumber: '987',
          ),
        );
        expect(await repository.readReleaseHistory(), isEmpty);
        expect(
          (await repository.readInstalledVersion())!.fullVersion,
          '9.8.7+987',
        );
      }
    },
  );

  test(
    'unavailable package info never falls back to the newest catalog entry',
    () async {
      final repository = AppInfoRepositoryImpl(
        bundle: _HistoryBundle('[]'),
        readPackageInfo: () =>
            Future.error(MissingPluginException('Unavailable metadata')),
      );
      expect(await repository.readInstalledVersion(), isNull);
      expect(
        const AppVersion(version: '1.0.0', buildNumber: '').fullVersion,
        '1.0.0',
      );
      expect(
        _old.matches(const AppVersion(version: '1.0.0', buildNumber: '11')),
        isFalse,
      );
      expect(
        const ReleaseEntry(
          version: '0.1.1',
          english: [],
          arabic: [],
        ).matches(const AppVersion(version: '0.1.1', buildNumber: '1')),
        isTrue,
      );
    },
  );

  for (final language in ['en', 'ar']) {
    testWidgets('About and licenses show a build override, $language', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _app(
          language: language,
          installed: const AppVersion(version: '9.8.7', buildNumber: '987'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${language == 'ar' ? 'الإصدار' : 'Version'} 9.8.7'),
        findsOneWidget,
      );
      expect(
        find.text('${language == 'ar' ? 'البناء' : 'Build'} 987'),
        findsOneWidget,
      );
      expect(find.textContaining('2.0.0'), findsNothing);
      final licenses = find.text(
        language == 'ar' ? 'تراخيص المصادر المفتوحة' : 'Open-source licenses',
      );
      await tester.ensureVisible(licenses);
      await tester.pumpAndSettle();
      await tester.tap(licenses);
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('9.8.7+987'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'history matches installed notes even when not first, $language',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          _app(
            language: language,
            history: true,
            installed: const AppVersion(version: '1.0.0', buildNumber: '10'),
          ),
        );
        await tester.pumpAndSettle();
        final note = find.text(
          language == 'ar' ? 'الإصدار الأصلي' : 'Original release',
        );
        await tester.scrollUntilVisible(note, 250);
        expect(note, findsOneWidget);
        expect(
          find.text(language == 'ar' ? 'الإصدار المثبّت' : 'Installed release'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('unknown identity and empty history remain usable, $language', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(language: language, installed: null, releases: [], history: true),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          language == 'ar'
              ? 'معلومات الإصدار غير متاحة.'
              : 'Version information is unavailable.',
        ),
        findsOneWidget,
      );
      final message = find.text(
        language == 'ar'
            ? 'سجل الإصدارات غير متاح.'
            : 'Release history is unavailable.',
      );
      await tester.scrollUntilVisible(message, 250);
      expect(message, findsOneWidget);
      expect(find.textContaining('null'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a mismatched build does not claim another build\'s notes', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        language: 'en',
        history: true,
        installed: const AppVersion(version: '2.0.0', buildNumber: '21'),
      ),
    );
    await tester.pumpAndSettle();
    final unavailable = find.text(
      'Release notes for the installed build are unavailable.',
    );
    await tester.scrollUntilVisible(unavailable, 250);
    expect(unavailable, findsOneWidget);
    expect(find.text('Installed release'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

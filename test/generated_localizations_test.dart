import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/design_system/presentation/typography/app_text.dart';

import 'support/arb_catalog.dart';

Map<String, dynamic> _catalog(String locale) =>
    jsonDecode(File('lib/l10n/arb/app_$locale.arb').readAsStringSync())
        as Map<String, dynamic>;

String _expected(String authored, Map<String, Object> arguments) {
  var value = decodeArbMessage(authored);
  for (final argument in arguments.entries) {
    value = value.replaceAll('{${argument.key}}', argument.value.toString());
  }
  return value;
}

void main() {
  final english = _catalog('en');
  final ids = english.keys.where((key) => !key.startsWith('@')).toSet();
  final resources = {for (final value in AppString.values) value.name: value};

  test('every authored ARB message has one generated typed resource', () {
    expect(ids, isNotEmpty);
    expect(resources.keys.toSet(), ids);
    expect(resources.length, AppString.values.length);
    expect(
      _catalog('ar').keys.where((key) => !key.startsWith('@')).toSet(),
      ids,
    );
  });

  for (final locale in ['en', 'ar']) {
    test(
      'generated $locale API preserves every message and Object placeholder',
      () {
        final catalog = _catalog(locale);
        final l10n = lookupAppLocalizations(Locale(locale));
        var parameterized = 0;
        for (final id in ids) {
          if (id == 'sceneCount') {
            continue; // Explicit plural expectations below.
          }
          final metadata = english['@$id'] as Map<String, dynamic>? ?? {};
          final declared =
              metadata['placeholders'] as Map<String, dynamic>? ?? {};
          final arguments = <String, Object>{
            for (final name in declared.keys) name: '[$name:42/{}\'قيمة]',
          };
          expect(
            resources[id]!.resolve(l10n, arguments),
            _expected(catalog[id] as String, arguments),
            reason:
                '$locale:$id must preserve authored text and argument values',
          );
          if (declared.isNotEmpty) {
            parameterized++;
            final numeric = <String, Object>{
              for (final name in declared.keys) name: 7.25,
            };
            expect(
              resources[id]!.resolve(l10n, numeric),
              _expected(catalog[id] as String, numeric),
              reason:
                  '$locale:$id retains the existing Object.toString contract',
            );
          }
        }
        expect(parameterized, greaterThan(0));
      },
    );
  }

  for (final generatedDelegate in [false, true]) {
    testWidgets(
      'typed labels follow locale changes with generated delegate=$generatedDelegate',
      (tester) async {
        final doneId = ids.singleWhere(
          (id) =>
              (english['@$id'] as Map<String, dynamic>?)?['x-legacyKey'] ==
              'Done',
        );
        final done = resources[doneId]!;
        Widget host(String locale) => MaterialApp(
          locale: Locale(locale),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: [
            if (generatedDelegate) AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  Text(done.resolve(context.l10n)),
                  AppText(done.resolve(context.l10n)),
                ],
              ),
            ),
          ),
        );
        await tester.pumpWidget(host('en'));
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsNWidgets(2));
        await tester.pumpWidget(host('ar'));
        await tester.pumpAndSettle();
        expect(find.text('تم'), findsNWidgets(2));
        expect(find.text('Done'), findsNothing);
        expect(
          Directionality.of(tester.element(find.text('تم').first)),
          TextDirection.rtl,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('legacy boundary preserves unknown content and known messages', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (value) {
            context = value;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    const userContent = "My user's Project Settings: {name} — محتوى المستخدم";
    expect(context.localizeMessage(userContent), userContent);
    const storedMessage = 'Stage: {stage}';
    expect(
      context.localizeMessage(storedMessage, {'stage': 'Review'}),
      arbArabicStrings[storedMessage]!.replaceAll('{stage}', 'Review'),
    );
    expect(context.l10n.localeName, 'ar');
  });

  testWidgets('an unsupported host locale uses the English resource fallback', (
    tester,
  ) async {
    late AppLocalizations fallback;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) {
            fallback = context.l10n;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(fallback.localeName, 'en');
    expect(AppString.done.resolve(fallback), 'Done');
    expect(tester.takeException(), isNull);
  });

  test('test fixture ICU decoding retains apostrophes and literal braces', () {
    expect(
      decodeArbMessage("User''s '{'value'}': {name}"),
      "User's {value}: {name}",
    );
  });
  test('scene counts use English and all Arabic plural categories', () {
    for (final row in [
      (0, 'No scenes', 'لا توجد مشاهد'),
      (1, '1 scene', 'مشهد واحد'),
      (2, '2 scenes', 'مشهدان'),
      (3, '3 scenes', '3 مشاهد'),
      (11, '11 scenes', '11 مشهدًا'),
      (100, '100 scenes', '100 مشهد'),
    ]) {
      for (final locale in ['en', 'ar']) {
        final expected = locale == 'en' ? row.$2 : row.$3;
        final l10n = lookupAppLocalizations(Locale(locale));
        expect(l10n.sceneCount(row.$1), expected);
        for (final count in <Object>[row.$1, row.$1.toString()]) {
          expect(
            AppString.sceneCount.resolve(l10n, {'count': count}),
            expected,
          );
        }
        expect(
          formatArbPlural(_catalog(locale)['sceneCount'] as String, locale, {
            'count': row.$1,
          }).replaceAll('{count}', row.$1.toString()),
          expected,
        );
      }
    }
    final english = lookupAppLocalizations(const Locale('en'));
    for (final arguments in <Map<String, Object>>[
      {},
      {'count': 'not a number'},
      {'count': double.infinity},
      {'count': double.nan},
    ]) {
      expect(
        () => AppString.sceneCount.resolve(english, arguments),
        throwsArgumentError,
      );
    }
  });
}

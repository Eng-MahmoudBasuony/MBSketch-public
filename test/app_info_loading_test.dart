import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/domain/use_cases/load_app_info.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_screen.dart';
import 'package:mbsketch/features/app_info/presentation/navigation/app_info_navigation.dart';
import 'package:mbsketch/features/app_info/presentation/release_history/release_history_page.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'support/app_info_fixture.dart';

Widget app(
  Widget child, {
  bool arabic = false,
  double scale = 1,
  bool dark = false,
}) => MaterialApp(
  theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
  locale: Locale(arabic ? 'ar' : 'en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: child,
);

void main() {
  testWidgets(
    'finite read starts both sources once and renders real loading then content',
    (tester) async {
      final version = Completer<AppVersion?>();
      final history = Completer<List<ReleaseEntry>>();
      final repository = AppInfoTestRepository(
        version: () => version.future,
        history: () => history.future,
      );
      await tester.pumpWidget(
        app(
          AppInfoScreen(
            load: LoadAppInfo(repository).call,
            destination: AppInfoDestination.about,
          ),
        ),
      );
      expect(find.text('Loading app information…'), findsOneWidget);
      expect(repository.versionReads, 1);
      expect(repository.historyReads, 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(repository.versionReads, 1);
      version.complete(installedVersion);
      history.complete([newRelease, oldRelease]);
      await tester.pumpAndSettle();
      expect(find.byType(AppInfoPage), findsOneWidget);
      expect(
        tester
            .widget<AppInfoPage>(find.byType(AppInfoPage))
            .info
            .currentRelease,
        same(oldRelease),
      );
      expect(find.text('Loading app information…'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('locale and theme rebuilds retain the same pending read', (
    tester,
  ) async {
    final pending = Completer<AppInfoSnapshot>();
    var reads = 0;
    Future<AppInfoSnapshot> load() {
      reads++;
      return pending.future;
    }

    Widget screen() =>
        AppInfoScreen(load: load, destination: AppInfoDestination.about);
    await tester.pumpWidget(app(screen()));
    await tester.pumpWidget(app(screen(), arabic: true, scale: 2, dark: true));
    expect(reads, 1);
    final context = tester.element(find.byType(AppInfoScreen));
    expect(find.text(context.l10n.loadingAppInfo), findsOneWidget);
    pending.completeError(StateError('Unavailable source'));
    await tester.pumpAndSettle();
    expect(find.text(context.l10n.appInfoLoadFailed), findsOneWidget);
    expect(reads, 1);
    expect(tester.takeException(), isNull);
  });

  for (final arabic in [false, true]) {
    testWidgets(
      'failure is visible and rapid retry is one request, arabic=$arabic',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 360));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var reads = 0;
        final retry = Completer<AppInfoSnapshot>();
        Future<AppInfoSnapshot> load() {
          reads++;
          if (reads == 1) throw StateError('Unavailable source');
          return retry.future;
        }

        await tester.pumpWidget(
          app(
            AppInfoScreen(load: load, destination: AppInfoDestination.history),
            arabic: arabic,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(AppInfoScreen));
        expect(find.text(context.l10n.appInfoLoadFailed), findsOneWidget);
        final button = tester.widget<FilledButton>(find.byType(FilledButton));
        button.onPressed!();
        button.onPressed!();
        expect(reads, 2);
        await tester.pump();
        expect(find.text(context.l10n.loadingAppInfo), findsOneWidget);
        retry.complete(
          AppInfoSnapshot(
            installedVersion: installedVersion,
            releases: [oldRelease],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ReleaseHistoryPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final fails in [false, true]) {
    testWidgets(
      'disposed loading view ignores late ${fails ? 'failure' : 'success'}',
      (tester) async {
        final pending = Completer<AppInfoSnapshot>();
        await tester.pumpWidget(
          app(
            AppInfoScreen(
              load: () => pending.future,
              destination: AppInfoDestination.about,
            ),
          ),
        );
        await tester.pumpWidget(const SizedBox());
        if (fails) {
          pending.completeError(StateError('Late failure'));
        } else {
          pending.complete(
            AppInfoSnapshot(
              installedVersion: installedVersion,
              releases: [oldRelease],
            ),
          );
        }
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }
}

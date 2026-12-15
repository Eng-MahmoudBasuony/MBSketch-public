import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_page.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_route.dart';
import 'package:mbsketch/features/app_info/presentation/navigation/app_info_navigation.dart';
import 'package:mbsketch/features/app_info/presentation/release_history/release_history_page.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'support/app_info_fixture.dart';

class PushObserver extends NavigatorObserver {
  int pushes = 0;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (previousRoute != null) pushes++;
  }
}

void main() {
  final info = AppInfoSnapshot(
    installedVersion: installedVersion,
    releases: [oldRelease],
  );

  testWidgets(
    'single entry rejects rapid opens, holds through pop transition and allows reopening',
    (tester) async {
      final observer = PushObserver();
      final first = Completer<AppInfoSnapshot>();
      var reads = 0;
      late BuildContext origin;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [observer],
          home: Builder(
            builder: (context) {
              origin = context;
              return const Scaffold();
            },
          ),
        ),
      );
      Future<AppInfoSnapshot> load() {
        reads++;
        return reads == 1 ? first.future : Future.value(info);
      }

      final route = AppInfoRoute.open(origin, load: load);
      await AppInfoRoute.open(
        origin,
        destination: AppInfoDestination.history,
        load: load,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(observer.pushes, 1);
      expect(reads, 1);
      expect(find.text('Loading app information…'), findsOneWidget);
      first.complete(info);
      await tester.pumpAndSettle();
      expect(find.byType(AppInfoPage), findsOneWidget);
      Navigator.of(origin).pop();
      await AppInfoRoute.open(origin, load: load);
      expect(observer.pushes, 1);
      await tester.pumpAndSettle();
      await route;
      final reopened = AppInfoRoute.open(
        origin,
        destination: AppInfoDestination.history,
        load: load,
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReleaseHistoryPage), findsOneWidget);
      expect(observer.pushes, 2);
      expect(reads, 2);
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();
      await reopened;
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'history and licenses each reject duplicate taps without reloading snapshot',
    (tester) async {
      final observer = PushObserver();
      var reads = 0;
      late BuildContext origin;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [observer],
          home: Builder(
            builder: (context) {
              origin = context;
              return const Scaffold();
            },
          ),
        ),
      );
      final route = AppInfoRoute.open(
        origin,
        load: () async {
          reads++;
          return info;
        },
      );
      await tester.pumpAndSettle();
      final history = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'What’s New'),
      );
      history.onTap!();
      history.onTap!();
      await tester.pumpAndSettle();
      expect(observer.pushes, 2);
      expect(find.byType(ReleaseHistoryPage), findsOneWidget);
      expect(reads, 1);
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();
      final licenses = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Open-source licenses'),
      );
      licenses.onTap!();
      licenses.onTap!();
      await tester.pumpAndSettle();
      expect(observer.pushes, 3);
      expect(find.byType(LicensePage), findsOneWidget);
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();
      await route;
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a disposed opening context cannot begin a new route or read', (
    tester,
  ) async {
    late BuildContext origin;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            origin = context;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
    var reads = 0;
    await AppInfoRoute.open(
      origin,
      load: () async {
        reads++;
        return info;
      },
    );
    expect(reads, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Navigator disposal releases the route wait while a read is pending',
    (tester) async {
      late BuildContext origin;
      final pending = Completer<AppInfoSnapshot>();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              origin = context;
              return const Scaffold();
            },
          ),
        ),
      );
      final route = AppInfoRoute.open(origin, load: () => pending.future);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await route;
      pending.completeError(StateError('Late source failure'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('separate Navigators have independent admission', (tester) async {
    final contexts = <BuildContext>[];
    final pending = Completer<AppInfoSnapshot>();
    var reads = 0;
    await tester.pumpWidget(
      Row(
        textDirection: TextDirection.ltr,
        children: [
          for (var i = 0; i < 2; i++)
            Expanded(
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Builder(
                  builder: (context) {
                    contexts.add(context);
                    return const Scaffold();
                  },
                ),
              ),
            ),
        ],
      ),
    );
    final routes = [
      for (final context in contexts)
        AppInfoRoute.open(
          context,
          load: () {
            reads++;
            return pending.future;
          },
        ),
    ];
    await tester.pump(const Duration(milliseconds: 400));
    expect(reads, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await Future.wait(routes);
    pending.complete(info);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'license route retains caller inherited theme like showLicensePage',
    (tester) async {
      late BuildContext origin;
      final local = ThemeData(
        colorSchemeSeed: Colors.red,
        brightness: Brightness.dark,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorSchemeSeed: Colors.blue),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Theme(
            data: local,
            child: Builder(
              builder: (context) {
                origin = context;
                return const Scaffold();
              },
            ),
          ),
        ),
      );
      final route = AppInfoNavigation.showLicenses(origin, info.installed);
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(LicensePage));
      expect(Theme.of(context).colorScheme, local.colorScheme);
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      await route;
      expect(tester.takeException(), isNull);
    },
  );
}

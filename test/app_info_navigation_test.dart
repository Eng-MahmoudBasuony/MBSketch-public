import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/domain/use_cases/load_app_info.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_cubit.dart';
import 'package:mbsketch/features/app_info/presentation/navigation/app_info_navigation.dart';

import 'app_info_cubit_test.dart'
    show AppInfoTestRepository, installedVersion, oldRelease;

void main() {
  testWidgets(
    'entry waits for prepared data and closes only its owned session',
    (tester) async {
      final version = Completer<AppVersion?>();
      final history = Completer<List<ReleaseEntry>>();
      final cubit = AppInfoCubit(
        LoadAppInfo(
          AppInfoTestRepository(
            version: () => version.future,
            history: () => history.future,
          ),
        ),
      );
      Future<void>? route;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () {
                  route = AppInfoNavigation.open(
                    context,
                    createCubit: () => cubit,
                    pageBuilder: (info) {
                      expect(info.currentRelease, same(oldRelease));
                      return const Scaffold(body: Text('Ready page'));
                    },
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(find.text('Ready page'), findsNothing);
      version.complete(installedVersion);
      history.complete([oldRelease]);
      await tester.pumpAndSettle();
      expect(find.text('Ready page'), findsOneWidget);
      expect(cubit.isClosed, isFalse);
      Navigator.of(tester.element(find.text('Ready page'))).pop();
      await tester.pumpAndSettle();
      await route;
      expect(cubit.isClosed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disposed opening context never pushes a late page', (
    tester,
  ) async {
    final version = Completer<AppVersion?>();
    final history = Completer<List<ReleaseEntry>>();
    final cubit = AppInfoCubit(
      LoadAppInfo(
        AppInfoTestRepository(
          version: () => version.future,
          history: () => history.future,
        ),
      ),
    );
    Future<void>? route;
    var pushed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              route = AppInfoNavigation.open(
                context,
                createCubit: () => cubit,
                pageBuilder: (_) {
                  pushed = true;
                  return const SizedBox();
                },
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpWidget(const SizedBox());
    version.complete(installedVersion);
    history.complete([oldRelease]);
    await tester.pump();
    await route;
    expect(pushed, isFalse);
    expect(cubit.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });
}

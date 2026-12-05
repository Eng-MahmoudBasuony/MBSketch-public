import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/app_info/domain/app_info_snapshot.dart';
import 'package:mbsketch/features/app_info/domain/app_version.dart';
import 'package:mbsketch/features/app_info/domain/release_entry.dart';
import 'package:mbsketch/features/app_info/domain/repositories/app_info_repository.dart';
import 'package:mbsketch/features/app_info/domain/use_cases/load_app_info.dart';
import 'package:mbsketch/features/app_info/presentation/app_info/app_info_cubit.dart';

class AppInfoTestRepository implements AppInfoRepository {
  AppInfoTestRepository({required this.version, required this.history});
  Future<AppVersion?> Function() version;
  Future<List<ReleaseEntry>> Function() history;
  int versionReads = 0, historyReads = 0;

  @override
  Future<AppVersion?> readInstalledVersion() {
    versionReads++;
    return version();
  }

  @override
  Future<List<ReleaseEntry>> readReleaseHistory() {
    historyReads++;
    return history();
  }
}

const oldRelease = ReleaseEntry(
  version: '1.0.0',
  build: 10,
  english: ['Original release'],
  arabic: ['الإصدار الأصلي'],
);
const newRelease = ReleaseEntry(
  version: '2.0.0',
  build: 20,
  english: ['New release'],
  arabic: ['الإصدار الجديد'],
);
const installedVersion = AppVersion(version: '1.0.0', buildNumber: '10');

void main() {
  test(
    'both sources start together; repeated load shares one owned operation',
    () async {
      final version = Completer<AppVersion?>();
      final history = Completer<List<ReleaseEntry>>();
      final repository = AppInfoTestRepository(
        version: () => version.future,
        history: () => history.future,
      );
      final cubit = AppInfoCubit(LoadAppInfo(repository));
      addTearDown(cubit.close);
      final first = cubit.load();
      expect(cubit.state, isA<AppInfoLoading>());
      expect(repository.versionReads, 1);
      expect(repository.historyReads, 1);
      expect(identical(cubit.load(), first), isTrue);
      history.complete([newRelease, oldRelease]);
      version.complete(installedVersion);
      final snapshot = await first;
      expect(snapshot.currentRelease, same(oldRelease));
      expect(snapshot.archive, [newRelease]);
      expect((cubit.state as AppInfoReady).info, same(snapshot));
      expect(() => snapshot.archive.clear(), throwsUnsupportedError);
      expect(() => snapshot.releases.add(oldRelease), throwsUnsupportedError);
    },
  );

  test(
    'unknown identity keeps catalog entries without borrowing their version',
    () {
      final source = [newRelease, oldRelease];
      final snapshot = AppInfoSnapshot(
        installedVersion: null,
        releases: source,
      );
      source.clear();
      expect(snapshot.installed, isA<InstalledVersionUnavailable>());
      expect(snapshot.installed.fullVersion, isNull);
      expect(snapshot.currentRelease, isNull);
      expect(snapshot.archive, [newRelease, oldRelease]);
      expect(snapshot.historyUnavailable, isFalse);
    },
  );

  test('failure releases pending load and retry can recover', () async {
    final failure = StateError('Unavailable source');
    final repository = AppInfoTestRepository(
      version: () async => throw failure,
      history: () async => [oldRelease],
    );
    final cubit = AppInfoCubit(LoadAppInfo(repository));
    addTearDown(cubit.close);
    await expectLater(cubit.load(), throwsA(isA<ParallelWaitError>()));
    expect(cubit.state, isA<AppInfoLoadFailed>());
    repository.version = () async => installedVersion;
    expect((await cubit.load()).currentRelease, same(oldRelease));
    expect(repository.versionReads, 2);
    expect(repository.historyReads, 2);
  });

  test('closed session rejects late publication and any new load', () async {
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
    final pending = cubit.load();
    final loading = cubit.state;
    await cubit.close();
    version.complete(installedVersion);
    history.complete([oldRelease]);
    expect((await pending).currentRelease, same(oldRelease));
    expect(cubit.state, same(loading));
    await expectLater(cubit.load(), throwsStateError);
  });
}

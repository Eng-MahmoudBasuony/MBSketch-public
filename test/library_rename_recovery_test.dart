import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _InterruptedRenamePreferences
    extends InMemorySharedPreferencesAsync {
  _InterruptedRenamePreferences() : super.empty();
  int? failAt;
  bool persistent = false;
  int mutations = 0;
  void _check() {
    final target = failAt;
    if (target == null) return;
    if (++mutations == target || (persistent && mutations > target)) {
      throw StateError('Interrupted rename write $mutations');
    }
  }

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    _check();
    return super.setString(key, value, options);
  }

  @override
  Future<bool> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async {
    _check();
    return super.clear(parameters, options);
  }
}

Future<void> _expectOriginal(ProjectStore store) async {
  final all = await store.library();
  expect(all.map((g) => g.name), ['old name', 'unrelated']);
  expect(
    (await store.libraryPage(
      offset: 0,
      limit: 20,
      query: 'old',
    )).graphics.single.id,
    'renamed',
  );
  expect(
    (await store.libraryPage(offset: 0, limit: 20, query: 'new')).graphics,
    isEmpty,
  );
  expect(await store.prefs.getString('mbsketch.library.rename.v1'), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final persistent in [false, true]) {
    for (var failure = 1; failure <= 4; failure++) {
      test(
        'rename interruption $failure, persistent=$persistent, restores item and index',
        () async {
          final previous = SharedPreferencesAsyncPlatform.instance;
          final prefs = _InterruptedRenamePreferences();
          SharedPreferencesAsyncPlatform.instance = prefs;
          try {
            final store = ProjectStore();
            await store.appendLibrary([
              Graphic(id: 'renamed', name: 'old name'),
              Graphic(id: 'other', name: 'unrelated'),
            ]);
            await store.prefs.setString('unrelated.preference', 'preserved');
            prefs.failAt = failure;
            prefs.persistent = persistent;
            await expectLater(
              store.renameLibraryGraphic('renamed', 'new name'),
              throwsStateError,
            );
            final disk = await prefs.getPreferences(
              const GetPreferencesParameters(filter: PreferencesFilters()),
              const SharedPreferencesOptions(),
            );
            // A fresh platform and repository model restart after process/storage loss.
            SharedPreferencesAsyncPlatform.instance =
                InMemorySharedPreferencesAsync.withData(disk);
            final restarted = ProjectStore();
            await _expectOriginal(restarted);
            expect(
              await restarted.prefs.getString('unrelated.preference'),
              'preserved',
            );
            await restarted.renameLibraryGraphic('renamed', 'new name');
            expect(
              (await restarted.libraryPage(
                offset: 0,
                limit: 20,
                query: 'new',
              )).graphics.single.name,
              'new name',
            );
            expect(
              (await restarted.libraryPage(
                offset: 0,
                limit: 20,
                query: 'old',
              )).graphics,
              isEmpty,
            );
          } finally {
            SharedPreferencesAsyncPlatform.instance = previous;
          }
        },
      );
    }
  }
  test('queued read observes a fully published rename', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    try {
      final store = ProjectStore();
      await store.appendLibrary([Graphic(id: 'item', name: 'old')]);
      final rename = store.renameLibraryGraphic('item', 'new');
      final read = store.libraryPage(offset: 0, limit: 20, query: 'new');
      await rename;
      expect((await read).graphics.single.name, 'new');
    } finally {
      SharedPreferencesAsyncPlatform.instance = previous;
    }
  });
}

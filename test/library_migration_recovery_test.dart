import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class InterruptedPreferences extends InMemorySharedPreferencesAsync {
  InterruptedPreferences(super.data, this.failAt) : super.withData();
  final int failAt;
  int writes = 0;
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    if (++writes == failAt) throw StateError('Simulated interrupted write');
    return super.setString(key, value, options);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (var failure = 1; failure <= 7; failure++) {
    test('migration resumes without loss after write $failure fails', () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      final originals = [
        for (var i = 0; i < 6; i++)
          Graphic(
            id: 'asset-$i',
            name: 'رسمة $i',
            svg: '<svg><path d="M0 0L${i + 1} 20"/></svg>',
          ),
      ];
      final legacy = jsonEncode(originals.map((g) => g.toJson()).toList());
      final platform = InterruptedPreferences({
        'opendoodler.library': legacy,
        'unrelated.project': 'must survive',
      }, failure);
      SharedPreferencesAsyncPlatform.instance = platform;
      await expectLater(
        ProjectStore().libraryPage(offset: 0, limit: 20),
        throwsStateError,
      );
      final disk = await platform.getPreferences(
        const GetPreferencesParameters(filter: PreferencesFilters()),
        const SharedPreferencesOptions(),
      );
      expect(disk['opendoodler.library'], legacy);
      expect(disk.containsKey('mbsketch.library.index.v1'), isFalse);
      // A fresh platform and repository model a restart with only durable data.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(disk);
      final restarted = ProjectStore();
      final page = await restarted.libraryPage(offset: 0, limit: 20);
      expect(page.total, 6);
      expect(
        page.graphics.map((g) => g.toJson()).toList(),
        originals.map((g) => g.toJson()).toList(),
      );
      expect(await restarted.prefs.getString('opendoodler.library'), legacy);
      expect(
        await restarted.prefs.getString('unrelated.project'),
        'must survive',
      );
      expect(
        (await ProjectStore().libraryPage(
          offset: 4,
          limit: 20,
        )).graphics.map((g) => g.id),
        ['asset-4', 'asset-5'],
      );
    });
  }
}

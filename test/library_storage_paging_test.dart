import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'legacy library migrates once and pages individual stored entries',
    () async {
      final graphics = [
        for (var i = 0; i < 55; i++)
          Graphic(
            id: 'graphic-$i',
            name: 'Saved graphic $i',
            svg: '<svg><path d="M0 0L$i $i"/></svg>',
          ),
      ];
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'opendoodler.library': jsonEncode([
              for (final graphic in graphics) graphic.toJson(),
            ]),
          });
      final store = ProjectStore();

      final first = await store.libraryPage(offset: 0, limit: 20);
      expect(first.total, 55);
      expect(first.graphics.length, 20);
      expect(first.graphics.first.id, 'graphic-0');
      final index = await store.prefs.getString('mbsketch.library.index.v1');
      expect(index, isNot(contains('<svg>')));

      // Once the durable index is published, reads no longer decode the legacy
      // all-in-one payload.
      await store.prefs.setString('opendoodler.library', '{broken legacy json');
      final third = await store.libraryPage(offset: 40, limit: 20);
      expect(third.graphics.map((graphic) => graphic.id), [
        for (var i = 40; i < 55; i++) 'graphic-$i',
      ]);

      await store.renameLibraryGraphic('graphic-42', 'Arabic lesson');
      final search = await store.libraryPage(
        offset: 0,
        limit: 20,
        query: 'arabic',
      );
      expect(search.total, 1);
      expect(search.graphics.single.id, 'graphic-42');
      await store.removeLibraryGraphic('graphic-42');
      expect(
        (await store.libraryPage(offset: 0, limit: 20, query: 'arabic')).total,
        0,
      );
    },
  );

  test(
    'LibraryCubit requests more storage pages and resets on search',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final store = ProjectStore();
      await store.saveLibrary([
        for (var i = 0; i < 48; i++)
          Graphic(id: 'item-$i', name: i >= 40 ? 'Arabic $i' : 'Item $i'),
      ]);
      final cubit = LibraryCubit(store);
      addTearDown(cubit.close);

      await cubit.load();
      expect(cubit.state.graphics.length, 20);
      expect(cubit.state.graphicsTotal, 48);
      expect(cubit.state.hasMoreGraphics, isTrue);
      await cubit.loadMoreGraphics();
      expect(cubit.state.graphics.length, 40);

      await cubit.searchGraphics(' Arabic ');
      expect(cubit.state.graphicsQuery, 'arabic');
      expect(cubit.state.graphics.length, 8);
      expect(cubit.state.graphicsTotal, 8);
      expect(cubit.state.hasMoreGraphics, isFalse);
    },
  );
}

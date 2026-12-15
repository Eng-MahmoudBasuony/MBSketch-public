import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'library_cubit_test.dart' show MemoryLibrary;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProjectStore repository;
  late LibraryCubit cubit;
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    repository = ProjectStore();
    cubit = LibraryCubit(repository);
    addTearDown(cubit.close);
  });

  Future<void> seed() async {
    await repository.saveLibrary([
      for (var i = 0; i < 55; i++) Graphic(id: 'id-$i', name: 'Match $i'),
    ]);
    await cubit.load();
  }

  Future<void> expectCompleteQuery() async {
    var requests = 0;
    while (cubit.state.hasMoreGraphics && requests++ < 10) {
      await cubit.loadMoreGraphics();
    }
    expect(cubit.state.hasMoreGraphics, isFalse);
    final expected = await repository.libraryPage(
      offset: 0,
      limit: 1000,
      query: cubit.state.graphicsQuery,
    );
    expect(
      cubit.state.graphics.map((g) => g.toJson()),
      expected.graphics.map((g) => g.toJson()),
    );
    expect(cubit.state.graphicsTotal, expected.total);
    expect(
      cubit.state.graphics.map((g) => g.id).toSet().length,
      cubit.state.graphics.length,
    );
  }

  test('append after a partial page does not skip unread rows or repeat the new row', () async {
    await seed();
    await cubit.addGraphic(Graphic(id: 'new', name: 'New artwork'));
    expect(cubit.state.graphicsTotal, 56);
    expect(cubit.state.hasMoreGraphics, isTrue);
    await expectCompleteQuery();
    expect(cubit.state.graphics.last.id, 'new');
  });

  test('fully loaded paged views expose new rows immediately', () async {
    await repository.saveLibrary([Graphic(id: 'first'), Graphic(id: 'second')]);
    await cubit.load();
    await cubit.addGraphic(Graphic(id: 'third'));
    expect(cubit.state.graphics.map((g) => g.id), ['first', 'second', 'third']);
    expect(cubit.state.graphicsTotal, 3);
    expect(cubit.state.hasMoreGraphics, isFalse);
  });

  test(
    'same-ID and duplicate-batch upserts preserve order and exact count',
    () async {
      await seed();
      await cubit.addGraphics([
        Graphic(id: 'id-2', name: 'Replaced visible'),
        Graphic(id: 'id-50', name: 'Replaced unread'),
        Graphic(id: 'new', name: 'Earlier value'),
        Graphic(id: 'new', name: 'Last value'),
      ]);
      expect(cubit.state.graphicsTotal, 56);
      expect(
        cubit.state.graphics.where((g) => g.id == 'id-2').single.name,
        'Replaced visible',
      );
      await expectCompleteQuery();
      expect(cubit.state.graphics.last.name, 'Last value');
      expect(cubit.state.graphics[50].name, 'Replaced unread');
    },
  );

  test('upserts and renames entering or leaving a filtered prefix preserve pagination', () async {
    await seed();
    await repository.appendLibrary([Graphic(id: 'outside', name: 'Other')]);
    await cubit.searchGraphics('match');
    await cubit.addGraphic(Graphic(id: 'id-50', name: 'Outside query'));
    expect(cubit.state.graphicsTotal, 54);
    await cubit.renameGraphic('outside', 'Match new member');
    expect(cubit.state.graphicsTotal, 55);
    await cubit.renameGraphic('id-2', 'Removed from query');
    expect(cubit.state.graphicsTotal, 54);
    await expectCompleteQuery();
    expect(cubit.state.graphics.any((g) => g.id == 'id-2'), isFalse);
    expect(cubit.state.graphics.any((g) => g.id == 'id-50'), isFalse);
    expect(cubit.state.graphics.last.id, 'outside');
  });

  test(
    'removing an unread row refreshes count without a gap after the prefix',
    () async {
      await seed();
      await cubit.removeGraphic('id-45');
      expect(cubit.state.graphicsTotal, 54);
      await cubit.removeGraphic('id-3');
      expect(cubit.state.graphicsTotal, 53);
      await expectCompleteQuery();
    },
  );

  test('legacy repositories use the same ID-based upsert semantics', () async {
    final legacy = MemoryLibrary();
    final controller = LibraryCubit(legacy);
    addTearDown(controller.close);
    await controller.addGraphics([Graphic(id: 'a'), Graphic(id: 'b')]);
    await controller.addGraphics([
      Graphic(id: 'a', name: 'Updated'),
      Graphic(id: 'c', name: 'First'),
      Graphic(id: 'c', name: 'Last'),
    ]);
    expect(controller.state.graphics.map((g) => g.id), ['a', 'b', 'c']);
    expect(controller.state.graphics.map((g) => g.name), [
      'Updated',
      'Graphic',
      'Last',
    ]);
    expect(controller.state.graphicsTotal, 3);
    expect(legacy.graphics, controller.state.graphics);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_favorites_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/domain/drawing_tool_catalog.dart';
import 'package:mbsketch/features/drawing/data/drawing_favorites_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class Store implements DrawingFavoritesStore {
  List<String> saved = [];
  final writes = <List<String>>[];
  Completer<List<String>>? loadGate;
  Completer<void>? writeGate;
  bool failRead = false, failWrite = false;
  int active = 0, maxActive = 0;
  @override
  Future<List<String>> read() async {
    if (failRead) throw StateError('read');
    return loadGate?.future ?? saved;
  }

  @override
  Future<void> write(List<String> tools) async {
    active++;
    if (active > maxActive) maxActive = active;
    writes.add(List.unmodifiable(tools));
    final gate = writeGate;
    writeGate = null;
    try {
      if (gate != null) await gate.future;
      if (failWrite) throw StateError('write');
      saved = List.of(tools);
    } finally {
      active--;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('favorites are immutable and independent of drawing drafts', () async {
    final drawing = DrawingCubit()..choose(DrawingTool.freehand);
    drawing.begin(const Offset(10, 20), 'scene');
    drawing.append(const Offset(50, 70));
    final draft = drawing.state;
    drawing.favorites.toggle(DrawingTool.wavyUnderline);
    expect(drawing.state, same(draft));
    expect(drawing.favorites.state.tools, {DrawingTool.wavyUnderline});
    expect(
      () => drawing.favorites.state.tools.add(DrawingTool.cross),
      throwsUnsupportedError,
    );
    drawing.favorites.toggle(DrawingTool.arrow);
    expect(drawing.favorites.state.tools, {DrawingTool.wavyUnderline});
    drawing.favorites.toggle(DrawingTool.wavyUnderline);
    expect(drawing.favorites.state.tools, isEmpty);
    await drawing.close();
    expect(drawing.favorites.isClosed, isTrue);
    drawing.favorites.toggle(DrawingTool.cross);
    expect(drawing.favorites.state.tools, isEmpty);
  });
  test(
    'local preferences survive reopening and ignore duplicate/unknown IDs',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      final store = LocalDrawingFavoritesStore();
      await store.write([
        'singleUnderline',
        'singleUnderline',
        'arrow',
        'unknown',
      ]);
      final first = DrawingFavoritesCubit(store: store);
      await first.ready;
      expect(first.state.tools, {DrawingTool.singleUnderline});
      first.toggle(DrawingTool.curvedArrow);
      await first.close();
      final second = DrawingFavoritesCubit(store: LocalDrawingFavoritesStore());
      await second.ready;
      expect(second.state.tools, {
        DrawingTool.singleUnderline,
        DrawingTool.curvedArrow,
      });
      await second.close();
    },
  );
  test(
    'changes during loading merge with saved favorites, including close',
    () async {
      final gate = Completer<List<String>>();
      final store = Store()..loadGate = gate;
      final cubit = DrawingFavoritesCubit(store: store);
      cubit.toggle(DrawingTool.cross);
      cubit.toggle(DrawingTool.checkmark);
      cubit.toggle(DrawingTool.checkmark);
      final closing = cubit.close();
      gate.complete(['singleUnderline', 'checkmark']);
      await closing;
      expect(store.saved.toSet(), {'singleUnderline', 'cross'});
      expect(cubit.isClosed, isTrue);
      expect(store.maxActive, 1);
    },
  );
  test(
    'rapid changes coalesce into one in-flight and one latest write',
    () async {
      final store = Store();
      final cubit = DrawingFavoritesCubit(store: store);
      await cubit.ready;
      final gate = Completer<void>();
      store.writeGate = gate;
      cubit.toggle(DrawingTool.singleUnderline);
      for (var i = 0; i < 1000; i++) {
        cubit.toggle(
          DrawingToolCatalog
              .presets[i % DrawingToolCatalog.presets.length]
              .tool,
        );
      }
      final expected = cubit.state.tools.map((t) => t.name).toSet();
      expect(store.writes.length, 1);
      expect(
        cubit.state.tools.length,
        lessThanOrEqualTo(DrawingToolCatalog.presets.length),
      );
      gate.complete();
      await cubit.close();
      expect(store.writes.length, 2);
      expect(store.maxActive, 1);
      expect(store.saved.toSet(), expected);
    },
  );
  test(
    'storage failures leave choices usable and next successful edit retries',
    () async {
      final store = Store()..failRead = true;
      final cubit = DrawingFavoritesCubit(store: store);
      await cubit.ready;
      expect(cubit.state.saveFailed, isTrue);
      store.failWrite = true;
      cubit.toggle(DrawingTool.cross);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.tools, {DrawingTool.cross});
      expect(cubit.state.saveFailed, isTrue);
      store.failWrite = false;
      cubit.toggle(DrawingTool.checkmark);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.saveFailed, isFalse);
      await cubit.close();
      expect(store.saved.toSet(), {'cross', 'checkmark'});
    },
  );
}

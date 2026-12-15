import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_palettes_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/data/drawing_palettes_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class Store implements DrawingPalettesStore {
  List<DrawingPalette> saved = [];
  final writes = <List<DrawingPalette>>[];
  Completer<List<DrawingPalette>>? loading;
  Completer<void>? writing;
  bool failRead = false, failWrite = false;
  int active = 0, maxActive = 0;
  @override
  Future<List<DrawingPalette>> read() async {
    if (failRead) throw StateError('read');
    return loading?.future ?? saved;
  }

  @override
  Future<void> write(List<DrawingPalette> palettes) async {
    active++;
    if (active > maxActive) maxActive = active;
    writes.add(List.of(palettes));
    final gate = writing;
    writing = null;
    try {
      if (gate != null) await gate.future;
      if (failWrite) throw StateError('write');
      saved = List.of(palettes);
    } finally {
      active--;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bounded immutable palettes preserve drafts, history and old states',
    () async {
      final c = DrawingCubit()..choose(DrawingTool.curvedArrow);
      c.begin(const Offset(1, 2), 'scene');
      final draft = c.state;
      final old = c.palettes.state;
      expect(c.palettes.save('   ', [1]), PaletteSaveResult.invalid);
      expect(c.palettes.save('a' * 41, [1]), PaletteSaveResult.invalid);
      expect(
        c.palettes.save('Empty', [-1, 0x100000000]),
        PaletteSaveResult.invalid,
      );
      expect(
        c.palettes.save(' Studio ', [
          1,
          1,
          0x11000002,
          -1,
          for (var i = 3; i < 1000; i++) i,
        ]),
        PaletteSaveResult.saved,
      );
      final first = c.palettes.state;
      expect(first.palettes.single.name, 'Studio');
      expect(first.palettes.single.colors, [
        for (var i = 1; i <= 8; i++) 0xff000000 | i,
      ]);
      expect(c.palettes.save('studio', [2]), PaletteSaveResult.duplicate);
      expect(() => first.palettes.clear(), throwsUnsupportedError);
      expect(
        () => first.palettes.single.colors.clear(),
        throwsUnsupportedError,
      );
      for (var i = 1; i < 12; i++) {
        expect(c.palettes.save('Palette $i', [i]), PaletteSaveResult.saved);
      }
      expect(c.palettes.save('Extra', [1]), PaletteSaveResult.full);
      c.palettes.remove('Studio');
      expect(first.palettes.single.name, 'Studio');
      expect(old.palettes, isEmpty);
      expect(c.state, same(draft));
      expect(c.recentColors.state.colors, isEmpty);
      expect(c.favorites.state.tools, isEmpty);
      await c.close();
      expect(c.palettes.isClosed, true);
      expect(c.palettes.save('Closed', [1]), PaletteSaveResult.unavailable);
    },
  );
  test(
    'value equality covers all observable state and suppresses no-op removal',
    () async {
      final a = DrawingPalette.validated('Ink', [1])!;
      final b = DrawingPalette.validated('Ink', [1])!;
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        DrawingPalettesState(palettes: [a]),
        DrawingPalettesState(palettes: [b]),
      );
      expect(
        DrawingPalettesState(palettes: [a]),
        isNot(DrawingPalettesState(palettes: [b], saveFailed: true)),
      );
      expect(
        DrawingPalettesState(loadFailed: true),
        isNot(DrawingPalettesState(loading: true)),
      );
      final c = DrawingPalettesCubit();
      final original = c.state;
      c.remove('absent');
      expect(c.state, same(original));
      await c.close();
    },
  );
  test(
    'loading gates edits and duplicate retry does not duplicate reads',
    () async {
      final gate = Completer<List<DrawingPalette>>();
      final store = Store()..loading = gate;
      final c = DrawingPalettesCubit(store: store);
      expect(c.save('New', [2]), PaletteSaveResult.unavailable);
      c.retry();
      gate.complete([
        DrawingPalette(name: 'Old', colors: [1]),
        DrawingPalette(name: 'old', colors: [2]),
        DrawingPalette(name: '', colors: [1]),
      ]);
      await c.ready;
      expect(c.state.palettes.map((p) => p.name), ['Old']);
      expect(store.writes, isEmpty);
      await c.close();
    },
  );
  test('read failure protects unread palettes, retry restores them', () async {
    final store = Store()
      ..failRead = true
      ..saved = [
        DrawingPalette(name: 'Original', colors: [1]),
      ];
    final c = DrawingPalettesCubit(store: store);
    await c.ready;
    expect(c.state.loadFailed, true);
    expect(c.save('Overwrite', [2]), PaletteSaveResult.unavailable);
    c.remove('Original');
    expect(store.writes, isEmpty);
    store.failRead = false;
    c.retry();
    await c.ready;
    expect(c.state.palettes.single.name, 'Original');
    await c.close();
  });
  test(
    '1000 edits coalesce to two serialized writes, close flushes latest',
    () async {
      final store = Store();
      final c = DrawingPalettesCubit(store: store);
      await c.ready;
      final gate = Completer<void>();
      store.writing = gate;
      c.save('Initial', [1]);
      await Future<void>.delayed(Duration.zero);
      for (var i = 0; i < 500; i++) {
        c.save('Transient', [i]);
        c.remove('Transient');
      }
      expect(store.writes.length, 1);
      expect(c.state.palettes.length, 1);
      final closing = c.close();
      gate.complete();
      await closing;
      expect(store.writes.length, 2);
      expect(store.maxActive, 1);
      expect(store.saved.single.name, 'Initial');
    },
  );
  test(
    'failed save keeps input and retry saves it without extra palette',
    () async {
      final store = Store()..failWrite = true;
      final c = DrawingPalettesCubit(store: store);
      await c.ready;
      c.save('Keep', [0xffffffff]);
      await Future<void>.delayed(Duration.zero);
      expect(c.state.saveFailed, true);
      expect(c.state.palettes.single.name, 'Keep');
      store.failWrite = false;
      c.retry();
      await c.close();
      expect(store.saved.single.colors, [0xffffffff]);
    },
  );
  test(
    'closing during pending load finishes without late state or writes',
    () async {
      final gate = Completer<List<DrawingPalette>>();
      final store = Store()..loading = gate;
      final c = DrawingPalettesCubit(store: store);
      var done = false;
      final closing = c.close().then((_) => done = true);
      await Future<void>.delayed(Duration.zero);
      expect(done, false);
      expect(c.save('Late', [1]), PaletteSaveResult.unavailable);
      gate.complete([
        DrawingPalette(name: 'Original', colors: [1]),
      ]);
      await closing;
      expect(c.isClosed, true);
      expect(store.writes, isEmpty);
    },
  );
  test(
    'local preferences reopen, discard corrupt entries and enforce bounds',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      await SharedPreferencesAsync().setStringList(
        LocalDrawingPalettesStore.key,
        [
          'invalid',
          'x' * 1025,
          '{"name":3,"colors":[]}',
          '{"name":"Empty","colors":[]}',
          '{"name":"White","colors":[4294967295,"bad",-1]}',
          '{"name":"white","colors":[1]}',
        ],
      );
      final c = DrawingPalettesCubit(store: LocalDrawingPalettesStore());
      await c.ready;
      expect(c.state.palettes.single.name, 'White');
      expect(c.state.palettes.single.colors, [0xffffffff]);
      c.save('أساسي', [0xff8647c9, 0xff000000]);
      await c.close();
      final reopened = DrawingPalettesCubit(store: LocalDrawingPalettesStore());
      await reopened.ready;
      expect(reopened.state.palettes.map((p) => p.name), ['White', 'أساسي']);
      await reopened.close();
    },
  );
}

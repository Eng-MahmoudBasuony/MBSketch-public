import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/data/saved_font_library.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_font_cubit.dart';

class _Library extends SavedFontLibrary {
  int writes = 0;
  final gate = Completer<SavedFont>();
  @override
  Future<List<SavedFont>> list() async => [];
  @override
  Future<SavedFont> save(String name, Uint8List bytes) {
    writes++;
    return gate.future;
  }

  @override
  Future<Uint8List> load(SavedFont font) async => Uint8List.fromList([1, 2, 3]);
}

class _RetryLibrary extends _Library {
  bool fail = true;
  @override
  Future<SavedFont> save(String name, Uint8List bytes) async {
    writes++;
    if (fail) throw const FormatException('broken font');
    return const SavedFont(
      id: 'retry',
      name: 'restored',
      fileName: 'restored.ttf',
    );
  }
}

class _Catalog extends _Library {
  bool fail = false;
  @override
  Future<List<SavedFont>> list() async {
    if (fail) throw StateError('offline');
    return [const SavedFont(id: 'test', name: 'Test', fileName: 'test.ttf')];
  }
}

void main() {
  test(
    'failed catalog refresh retains results and isolated errors until retry',
    () async {
      final library = _Catalog();
      bool fail = false;
      final cubit = TextFontCubit(
        library: library,
        discover: () async {
          if (fail) throw StateError('offline');
          return [('device', '/device')];
        },
      );
      addTearDown(cubit.close);
      await cubit.load();
      library.fail = fail = true;
      await cubit.load();
      expect(cubit.state.fonts.single.$1, 'device');
      expect(cubit.state.saved.single.id, 'test');
      expect(cubit.state.deviceReadFailed, isTrue);
      expect(cubit.state.savedReadFailed, isTrue);
      library.fail = false;
      await cubit.load(refreshDevice: false);
      expect(cubit.state.savedReadFailed, isFalse);
      expect(cubit.state.deviceReadFailed, isTrue);
      await cubit.open('bad', () async => throw StateError('bad'));
      expect(cubit.state.refreshFailed, isTrue);
      fail = false;
      await cubit.load();
      expect(cubit.state.refreshFailed, isFalse);
      expect(cubit.state.error, isNotNull);
    },
  );
  test(
    'saved refresh does not discard a pending independent device scan',
    () async {
      final scan = Completer<List<(String, String)>>();
      final cubit = TextFontCubit(
        library: _Library(),
        discover: () => scan.future,
      );
      addTearDown(cubit.close);
      final loading = cubit.load();
      await cubit.load(refreshDevice: false);
      scan.complete([('device', '/device')]);
      await loading;
      expect(cubit.state.fonts, [('device', '/device')]);
    },
  );

  test('failed save remains visible across reads and can retry; public path propagates', () async {
    final library = _RetryLibrary();
    final cubit = TextFontCubit(library: library, discover: () async => []);
    addTearDown(cubit.close);
    expect(await cubit.save('broken.ttf', () async => Uint8List(12)), isNull);
    expect(cubit.state.busy, isFalse);
    expect(cubit.state.error, 'Unable to save this font file.');
    await cubit.load();
    expect(cubit.state.error, 'Unable to save this font file.');
    await expectLater(
      cubit.save('broken.ttf', () async => Uint8List(12), throwOnFailure: true),
      throwsFormatException,
    );
    library.fail = false;
    expect(
      (await cubit.save('restored.ttf', () async => Uint8List(12)))!.$1,
      'restored',
    );
    expect(cubit.state.error, isNull);
    expect(cubit.state.busy, isFalse);
  });
  test(
    'old discovery cannot overwrite newer catalog or mutate exposed lists',
    () async {
      final first = Completer<List<(String, String)>>();
      var calls = 0;
      final cubit = TextFontCubit(
        library: _Library(),
        discover: () =>
            calls++ == 0 ? first.future : Future.value([('new', '/new')]),
      );
      addTearDown(cubit.close);
      final old = cubit.load();
      await cubit.load();
      first.complete([('old', '/old')]);
      await old;
      expect(cubit.state.fonts, [('new', '/new')]);
      expect(() => cubit.state.fonts.clear(), throwsUnsupportedError);
    },
  );
  test('catalog reads preserve pending write and closed font operations return no selection', () async {
    final library = _Library();
    final cubit = TextFontCubit(library: library, discover: () async => []);
    final pending = cubit.save('first.ttf', () async => Uint8List(12));
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.busy, isTrue);
    await cubit.load();
    expect(cubit.state.busy, isTrue);
    expect(
      await cubit.save('duplicate.ttf', () async => Uint8List(12)),
      isNull,
    );
    expect(library.writes, 1);
    await cubit.close();
    library.gate.complete(
      const SavedFont(id: 'saved', name: 'first', fileName: 'first.ttf'),
    );
    expect(await pending, isNull);
  });
}

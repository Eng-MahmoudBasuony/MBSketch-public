import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/data/downloadable_fonts.dart';
import 'package:mbsketch/features/text_editing/presentation/font_download/font_download_cubit.dart';

const _font = DownloadableFont('one', 'One', 'https://example.invalid/one', '');
const _other = DownloadableFont(
  'two',
  'Two',
  'https://example.invalid/two',
  '',
);

class _Fonts extends DownloadableFonts {
  Future<List<DownloadableFont>> Function() catalogRequest = () async => [
    _font,
  ];
  Future<Uint8List?> Function(DownloadableFont) cacheRequest = (_) async =>
      null;
  Future<Uint8List> Function(DownloadableFont) fontRequest = (_) async =>
      Uint8List.fromList([1]);
  int obtains = 0;

  @override
  Future<List<DownloadableFont>> catalog() => catalogRequest();
  @override
  Future<Uint8List?> cached(DownloadableFont font) => cacheRequest(font);
  @override
  Future<Uint8List> obtain(DownloadableFont font) {
    obtains++;
    return fontRequest(font);
  }
}

void main() {
  test(
    'a new cache read does not retain an obsolete downloaded badge',
    () async {
      final repository = _Fonts();
      final cubit = FontDownloadCubit(repository);
      addTearDown(cubit.close);
      await cubit.obtain(_font);
      expect(cubit.state.saved, contains(_font.id));
      await cubit.load();
      expect(cubit.state.saved, isNot(contains(_font.id)));
    },
  );

  test(
    'catalog completion preserves a pending download and duplicate guard',
    () async {
      final pending = Completer<Uint8List>();
      final repository = _Fonts()..fontRequest = (_) => pending.future;
      final cubit = FontDownloadCubit(repository);
      addTearDown(cubit.close);
      final download = cubit.obtain(_font);
      await cubit.load();
      expect(cubit.state.busy, _font.id);
      expect(await cubit.obtain(_other), isNull);
      expect(repository.obtains, 1);
      pending.complete(Uint8List.fromList([1]));
      expect(await download, [1]);
      expect(cubit.state.busy, isNull);
      expect(cubit.state.saved, contains(_font.id));
    },
  );

  test('late catalog success cannot erase a download failure', () async {
    final catalog = Completer<List<DownloadableFont>>();
    final repository = _Fonts();
    repository.catalogRequest = () => catalog.future;
    repository.fontRequest = (_) async =>
        throw const FormatException('download');
    final cubit = FontDownloadCubit(repository);
    addTearDown(cubit.close);
    final load = cubit.load();
    expect(await cubit.obtain(_font), isNull);
    final failure = cubit.state.error;
    expect(failure, isNotNull);
    catalog.complete([_font]);
    await load;
    expect(cubit.state.error, failure);
    expect(cubit.state.loading, false);
    expect(cubit.state.busy, isNull);
  });

  test('catalog failure cannot release another in-flight download', () async {
    final pending = Completer<Uint8List>();
    final repository = _Fonts();
    repository.catalogRequest = () async =>
        throw const FormatException('catalog');
    repository.fontRequest = (_) => pending.future;
    final cubit = FontDownloadCubit(repository);
    addTearDown(cubit.close);
    final download = cubit.obtain(_font);
    await cubit.load();
    expect(cubit.state.busy, _font.id);
    final catalogFailure = cubit.state.error;
    pending.complete(Uint8List.fromList([1]));
    await download;
    expect(cubit.state.busy, isNull);
    expect(cubit.state.error, catalogFailure);
    repository.catalogRequest = () async => [_font];
    await cubit.load();
    expect(cubit.state.error, isNull);
  });

  test(
    'a late cache snapshot retains a font downloaded during that read',
    () async {
      final cached = Completer<Uint8List?>();
      final repository = _Fonts()..cacheRequest = (_) => cached.future;
      final cubit = FontDownloadCubit(repository);
      addTearDown(cubit.close);
      final load = cubit.load();
      await Future<void>.delayed(Duration.zero);
      await cubit.obtain(_font);
      final accepted = cubit.state;
      cached.complete(null);
      await load;
      expect(cubit.state.saved, contains(_font.id));
      expect(accepted.saved, contains(_font.id));
      expect(() => cubit.state.saved.add('mutated'), throwsUnsupportedError);
      expect(() => cubit.state.fonts.clear(), throwsUnsupportedError);
    },
  );

  for (final oldFails in [false, true]) {
    test('superseded catalog result is ignored; failure=$oldFails', () async {
      final older = Completer<List<DownloadableFont>>();
      var calls = 0;
      final repository = _Fonts()
        ..catalogRequest = () =>
            ++calls == 1 ? older.future : Future.value([_other]);
      final cubit = FontDownloadCubit(repository);
      addTearDown(cubit.close);
      final oldRead = cubit.load();
      await cubit.load();
      final accepted = cubit.state;
      if (oldFails) {
        older.completeError(const FormatException('late failure'));
      } else {
        older.complete([_font]);
      }
      await oldRead;
      expect(cubit.state, same(accepted));
      expect(cubit.state.fonts.map((font) => font.id), [_other.id]);
      expect(cubit.state.error, isNull);
    });
  }

  test(
    'close rejects late bytes and later commands without another request',
    () async {
      final pending = Completer<Uint8List>();
      final repository = _Fonts()..fontRequest = (_) => pending.future;
      final cubit = FontDownloadCubit(repository);
      final download = cubit.obtain(_font);
      final state = cubit.state;
      await cubit.close();
      pending.complete(Uint8List.fromList([1]));
      expect(await download, isNull);
      expect(await cubit.obtain(_other), isNull);
      await cubit.load();
      expect(repository.obtains, 1);
      expect(cubit.state, same(state));
    },
  );
}

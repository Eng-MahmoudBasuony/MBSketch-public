import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/image_editor_cubit.dart';

class _BorrowedStore extends ArtworkStore {
  bool disposed = false;
  @override
  Future<void> dispose() async {
    disposed = true;
    await super.dispose();
  }
}

void main() {
  late _BorrowedStore store;
  late Graphic original;
  setUp(() {
    store = _BorrowedStore();
    original = Graphic(
      id: 'raster',
      sourceJson: freezeSource({
        'custom': 'retained',
        rasterArtworkKey: {'bytes': 'source', 'customRaster': true},
        imageElementKey: const ImageElement(
          borderWidth: 2,
          backgroundColor: 0xffffffff,
        ).toJson(),
      }),
    );
  });
  tearDown(() => store.dispose());

  test(
    'invalid buffers retain last valid ARGB and block only draft application',
    () async {
      final draft = ImageEditorCubit(
        original,
        store,
        prepare: (value) async => value,
      );
      final before = original.toJson();
      draft.colorInput('borderColor', ' #80123456 ');
      final valid = draft.state;
      draft.colorInput('borderColor', '#broken');
      draft.colorInput('backgroundColor', 'bad');
      expect(draft.state.style['borderColor'], 0x80123456);
      expect(draft.state.canApply, false);
      draft.background(false);
      expect(draft.state.invalidColors, {'borderColor'});
      expect(await draft.apply(), isNull);
      draft.colorInput('borderColor', '#12aB34');
      expect(draft.state.style['borderColor'], 0xff12ab34);
      expect(valid.style['borderColor'], 0x80123456);
      expect(() => valid.style['padding'] = 20, throwsUnsupportedError);
      final result = (await draft.apply())!;
      expect(result.sourceJson['custom'], 'retained');
      expect(rasterArtwork(result)!['bytes'], 'source');
      expect(rasterArtwork(result)!['customRaster'], true);
      expect(original.toJson(), before);
      await draft.close();
      expect(store.disposed, false);
    },
  );

  test('Apply captures activation snapshot, blocks duplicate and ignores late completion', () async {
    final gate = Completer<Graphic>();
    Graphic? activated;
    var calls = 0;
    final draft = ImageEditorCubit(
      original,
      store,
      prepare: (value) {
        calls++;
        activated = value;
        return gate.future;
      },
    );
    draft.delay(2);
    draft.crop(const Rect.fromLTWH(.1, .2, .5, .6));
    final pending = draft.apply();
    expect(await draft.apply(), isNull);
    draft.delay(3);
    expect(activated!.delay, 2);
    expect(calls, 1);
    await draft.close();
    gate.complete(activated);
    expect(await pending, isNull);
    expect(store.disposed, false);
  });

  test('preparation failure preserves draft and allows retry', () async {
    var fail = true;
    final draft = ImageEditorCubit(
      original,
      store,
      prepare: (value) async {
        if (fail) throw StateError('decode');
        return value;
      },
    );
    draft.padding(7);
    expect(await draft.apply(), isNull);
    expect(draft.state.preparationFailed, true);
    expect(draft.state.canApply, true);
    expect(draft.state.style['padding'], 7);
    fail = false;
    expect(await draft.apply(), isNotNull);
    expect(await draft.apply(), isNull);
    await draft.close();
  });
}

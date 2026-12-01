import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';

Future<ui.Image> makeImage() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawColor(const ui.Color(0xff123456), ui.BlendMode.src);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(2, 2);
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'single flight owns exactly five named decoded images until disposal',
    () async {
      final reads = <String>[];
      final images = <ui.Image>[];
      final assets = StartupArtworkAssets(
        decodeAsset: (asset) async {
          reads.add(asset);
          final image = await makeImage();
          images.add(image);
          return image;
        },
      );
      final first = assets.load();
      expect(assets.load(), same(first));
      await first;
      expect(reads, [
        StartupArtworkAssets.paperAsset,
        StartupArtworkAssets.logoAsset,
        StartupArtworkAssets.strokeAsset,
        StartupArtworkAssets.pencilAsset,
        StartupArtworkAssets.captionAsset,
      ]);
      expect(assets.isReady, true);
      expect(assets.error, null);
      expect({
        assets.paper,
        assets.logo,
        assets.stroke,
        assets.pencil,
        assets.caption,
      }, images.toSet());
      expect(assets.load(), same(first));
      expect(images.every((image) => !image.debugDisposed), true);
      await assets.dispose();
      await assets.dispose();
      expect(images.every((image) => image.debugDisposed), true);
      expect(assets.isReady, false);
      expect(assets.isDisposed, true);
      expect([
        assets.paper,
        assets.logo,
        assets.stroke,
        assets.pencil,
        assets.caption,
      ], everyElement(isNull));
    },
  );

  test('only explicit Retry discards failure, preserves successful image identities', () async {
    var fail = true;
    final counts = <String, int>{};
    final assets = StartupArtworkAssets(
      decodeAsset: (asset) async {
        counts.update(asset, (count) => count + 1, ifAbsent: () => 1);
        if (asset == StartupArtworkAssets.strokeAsset && fail) {
          throw StateError('decode');
        }
        return makeImage();
      },
    );
    await assets.load();
    final paper = assets.paper,
        logo = assets.logo,
        pencil = assets.pencil,
        caption = assets.caption;
    expect(assets.isReady, false);
    expect(assets.error, isA<StateError>());
    fail = false;
    await assets.load();
    expect(counts.values, everyElement(1));
    await assets.retryFailed();
    expect(assets.isReady, true);
    expect(assets.error, null);
    expect(assets.paper, same(paper));
    expect(assets.logo, same(logo));
    expect(assets.pencil, same(pencil));
    expect(assets.caption, same(caption));
    expect(counts[StartupArtworkAssets.strokeAsset], 2);
    expect(counts[StartupArtworkAssets.paperAsset], 1);
    await assets.dispose();
  });

  test('closing pending load disposes every late decoded image and never resurrects owner', () async {
    final gate = Completer<void>();
    final images = <ui.Image>[];
    final assets = StartupArtworkAssets(
      decodeAsset: (_) async {
        await gate.future;
        final image = await makeImage();
        images.add(image);
        return image;
      },
    );
    final loading = assets.load();
    final closing = assets.dispose();
    expect(assets.isDisposed, true);
    gate.complete();
    await loading;
    await closing;
    await assets.retryFailed();
    await assets.load();
    expect(images.length, 5);
    expect(images.every((image) => image.debugDisposed), true);
    expect(assets.isReady, false);
    expect(assets.error, null);
  });

  test(
    'late decode error after close is not retained and no retry work starts',
    () async {
      final gate = Completer<void>();
      var decodes = 0;
      final assets = StartupArtworkAssets(
        decodeAsset: (_) async {
          decodes++;
          await gate.future;
          throw StateError('late decode');
        },
      );
      final loading = assets.load();
      final closing = assets.dispose();
      gate.complete();
      await loading;
      await closing;
      await assets.retryFailed();
      expect(decodes, 5);
      expect(assets.error, null);
    },
  );

  test('retry while first load pending waits without duplicating successful decodes', () async {
    final gate = Completer<void>();
    var decodes = 0;
    final assets = StartupArtworkAssets(
      decodeAsset: (_) async {
        decodes++;
        await gate.future;
        return makeImage();
      },
    );
    final loading = assets.load();
    final retry = assets.retryFailed();
    gate.complete();
    await loading;
    await retry;
    expect(decodes, 5);
    expect(assets.isReady, true);
    await assets.dispose();
  });
}

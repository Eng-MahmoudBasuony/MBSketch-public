import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/assets/brand_assets.dart';
import 'package:mbsketch/features/startup/data/startup_artwork_assets.dart';
import 'package:mbsketch/features/design_system/presentation/branding/brand_logo.dart';

Future<ui.Image> decode(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'MB patch preserves all pixels outside its mask and every Sketch pixel',
    () async {
      final before = await decode('test/fixtures/branding/wordmark-before.png');
      final after = await decode(BrandAssets.wordmark);
      try {
        expect(after.width, before.width);
        expect(after.height, before.height);
        final a = (await before.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!.buffer.asUint8List();
        final b = (await after.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        ))!.buffer.asUint8List();
        var changes = 0;
        for (var y = 0; y < before.height; y++) {
          for (var x = 0; x < before.width; x++) {
            final i = (y * before.width + x) * 4;
            final protected =
                x >= 280 ||
                y < 60 ||
                y >= 204 ||
                (a[i + 3] > 0 && a[i + 2] - a[i] > 12);
            if (protected) {
              expect(
                b.sublist(i, i + 4),
                a.sublist(i, i + 4),
                reason: 'Protected pixel $x,$y',
              );
            }
            if (a[i] != b[i] ||
                a[i + 1] != b[i + 1] ||
                a[i + 2] != b[i + 2] ||
                a[i + 3] != b[i + 3]) {
              changes++;
            }
          }
        }
        expect(changes, greaterThan(1000));
        expect(StartupArtworkAssets.logoAsset, BrandAssets.wordmark);
      } finally {
        before.dispose();
        after.dispose();
      }
    },
  );
  test('rebranding parchment preserves every canvas paper pixel', () async {
    final before = await decode(
      'test/fixtures/branding/parchment-paper-before.png',
    );
    final after = await decode('assets/backgrounds/branded-parchment.png');
    try {
      final a = (await before.toByteData())!.buffer.asUint8List();
      final b = (await after.toByteData())!.buffer.asUint8List();
      for (var y = 0; y < before.height; y++) {
        final i = y * before.width * 4, j = ((y + 180) * after.width + 220) * 4;
        expect(
          b.sublist(j, j + before.width * 4),
          a.sublist(i, i + before.width * 4),
        );
      }
    } finally {
      before.dispose();
      after.dispose();
    }
  });
  for (final brightness in Brightness.values) {
    testWidgets(
      'shared wordmark uses approved image in $brightness without native font substitution',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: const Scaffold(body: BrandWordmark()),
          ),
        );
        await tester.pumpAndSettle();
        final image = tester.widget<Image>(find.byType(Image));
        expect((image.image as AssetImage).assetName, BrandAssets.wordmark);
        expect(find.byType(RichText), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  test('all shipped launcher PNG sizes retain the approved identity', () async {
    final paths = <String>[
      ...Directory('macos/Runner/Assets.xcassets/MBSketchIcon.appiconset')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .map((f) => f.path),
      ...Directory('ios/Runner/Assets.xcassets/AppIcon.appiconset')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .map((f) => f.path),
      ...Directory('android/app/src/main/res')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('ic_launcher.png'))
          .map((f) => f.path),
      ...Directory('web/icons')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .map((f) => f.path),
    ];
    expect(paths.length, greaterThan(25));
    for (final path in paths) {
      final image = await decode(path);
      try {
        expect(image.width, image.height, reason: path);
        final pixels = (await image.toByteData())!.buffer.asUint8List();
        expect(
          pixels.take(4),
          path.startsWith('macos/') ? [0, 0, 0, 0] : [29, 29, 29, 255],
          reason: path,
        );
        expect(pixels.any((v) => v > 200), isTrue, reason: path);
      } finally {
        image.dispose();
      }
    }
  });
  test(
    'maskable launcher foreground stays inside the platform safe circle',
    () async {
      for (final edge in [192, 512]) {
        final image = await decode('web/icons/Icon-maskable-$edge.png');
        try {
          final bytes = (await image.toByteData())!.buffer.asUint8List();
          for (var y = 0; y < edge; y++) {
            for (var x = 0; x < edge; x++) {
              final dx = x - edge / 2, dy = y - edge / 2;
              if (dx * dx + dy * dy > edge * edge * .16) {
                final i = (y * edge + x) * 4;
                expect(bytes.sublist(i, i + 3), [
                  29,
                  29,
                  29,
                ], reason: 'Safe mask $edge at $x,$y');
              }
            }
          }
        } finally {
          image.dispose();
        }
      }
    },
  );
}

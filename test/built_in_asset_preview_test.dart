import 'support/async_test_driver.dart';

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/application/default_demo_project.dart';
import 'package:mbsketch/core/rendering/svg_paint.dart';
import 'package:mbsketch/features/library/presentation/library_manager/widgets/built_in_asset_preview.dart';

class RecordingBundle extends CachingAssetBundle {
  RecordingBundle(this.resolve);
  final Future<String> Function(String) resolve;
  final reads = <String>[];
  @override
  Future<String> loadString(String key, {bool cache = true}) {
    reads.add(key);
    return resolve(key);
  }

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);
}

Widget host(
  String asset,
  AssetBundle bundle, {
  double size = 180,
  bool dark = false,
}) => MaterialApp(
  theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
  home: DefaultAssetBundle(
    bundle: bundle,
    child: Center(
      child: RepaintBoundary(
        key: const ValueKey('capture'),
        child: SizedBox(
          width: size,
          height: size,
          child: ColoredBox(
            color: Colors.white,
            child: BuiltInAssetPreview(asset: asset),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'official thumbnails preserve Flutter blue and fit both complete vectors into the card',
    (tester) async {
      final originals = await tester.runAsync(
        () async => {
          for (final asset in [flutterDemoAsset, dashDemoAsset])
            asset: await rootBundle.loadString(asset),
        },
      );
      final bundle = RecordingBundle((asset) async => originals![asset]!);
      for (final asset in [flutterDemoAsset, dashDemoAsset]) {
        await tester.pumpWidget(host(asset, bundle));
        for (
          var frame = 0;
          frame < 300 && find.byType(SvgPicture).evaluate().isEmpty;
          frame++
        ) {
          await pumpRealIoFrame(tester);
        }
        expect(find.byType(SvgPicture), findsOneWidget);
        await tester.pumpAndSettle();
        final picture = tester.widget<SvgPicture>(find.byType(SvgPicture));
        expect(picture.fit, BoxFit.contain);
        expect(
          tester.getSize(
            find
                .descendant(
                  of: find.byType(BuiltInAssetPreview),
                  matching: find.byType(FittedBox),
                )
                .first,
          ),
          const Size(180, 180),
        );
        // Complete the real SVG/embedded-image decoder before requesting a GPU
        // readback. Both operations must run outside the fake widget clock.
        await tester.runAsync(() async {
          final decoded = await vg.loadPicture(picture.bytesLoader, null);
          decoded.picture.dispose();
        });
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('capture')),
        );
        final bytes = (await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List();
          } finally {
            image.dispose();
          }
        }))!;
        final expected = (await tester.runAsync(() async {
          final source = await SvgPaint(originals![asset]!, <String>{}).load();
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder)
            ..drawColor(Colors.white, ui.BlendMode.src);
          final scale =
              180 /
              (source.size.width > source.size.height
                  ? source.size.width
                  : source.size.height);
          canvas.translate(
            (180 - source.size.width * scale) / 2,
            (180 - source.size.height * scale) / 2,
          );
          canvas.scale(scale);
          canvas.drawPicture(source.picture);
          final picture = recorder.endRecording();
          final image = await picture.toImage(180, 180);
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List();
          } finally {
            image.dispose();
            picture.dispose();
            source.picture.dispose();
          }
        }))!;
        expect(
          bytes,
          orderedEquals(expected),
          reason:
              '$asset thumbnail must preserve the complete centered source artwork, not merely some colored pixels',
        );
        var blue = 0, ink = 0, left = 180, right = -1, top = 180, bottom = -1;
        for (var y = 0; y < 180; y++) {
          for (var x = 0; x < 180; x++) {
            final n = (y * 180 + x) * 4;
            if (bytes[n + 2] > bytes[n] + 35 && bytes[n + 1] > bytes[n] + 20) {
              blue++;
            }
            if (bytes[n] < 230 || bytes[n + 1] < 230 || bytes[n + 2] < 230) {
              ink++;
              left = x < left ? x : left;
              right = x > right ? x : right;
              top = y < top ? y : top;
              bottom = y > bottom ? y : bottom;
            }
          }
        }
        expect(
          ink,
          greaterThan(500),
          reason: 'Artwork must be visible at card scale',
        );
        expect(
          right - left,
          greaterThan(90),
          reason: 'Intrinsic24px icons must fit the available card',
        );
        expect(bottom - top, greaterThan(90));
        if (asset == flutterDemoAsset) {
          expect(
            blue,
            greaterThan(2000),
            reason: 'Resolve original CSS colors before SVG compilation',
          );
        }
      }
      expect(bundle.reads, [flutterDemoAsset, dashDemoAsset]);
    },
  );

  testWidgets(
    'preparation is retained across rebuilds, source swaps reject old results, bundle changes reload',
    (tester) async {
      final first = Completer<String>(), second = Completer<String>();
      final bundle = RecordingBundle(
        (asset) => asset == 'first' ? first.future : second.future,
      );
      await tester.pumpWidget(host('first', bundle));
      await tester.pumpWidget(host('first', bundle, size: 150, dark: true));
      expect(bundle.reads, ['first']);
      await tester.pumpWidget(host('second', bundle));
      first.complete(
        '<svg width="10" height="10"><path d="M0 0H10V10Z"/></svg>',
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsNothing);
      second.complete(
        '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><path d="M0 0H10V10Z" fill="blue"/></svg>',
      );
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(bundle.reads, ['first', 'second']);
      final replacement = RecordingBundle(
        (_) async => '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><circle cx="10" cy="10" r="9"/></svg>',
      );
      await tester.pumpWidget(host('second', replacement));
      await tester.pumpAndSettle();
      expect(replacement.reads, ['second']);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'thumbnail failure is bounded and late completion after disposal is ignored',
    (tester) async {
      final pending = Completer<String>();
      final bundle = RecordingBundle(
        (asset) => asset == 'failure'
            ? Future.error(StateError('unavailable'))
            : pending.future,
      );
      await tester.pumpWidget(host('failure', bundle));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      await tester.pumpWidget(host('pending', bundle));
      expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
      await tester.pumpWidget(const SizedBox());
      pending.completeError(StateError('late unavailable'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'simultaneous source and bundle swaps prepare only the current owner and catch synchronous failures',
    (tester) async {
      const svg =
          '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><path d="M0 0H10V10Z"/></svg>';
      final previous = RecordingBundle((asset) {
        if (asset != 'previous') {
          throw StateError('Old bundle received new source');
        }
        return Future.value(svg);
      });
      final current = RecordingBundle((asset) {
        if (asset == 'sync-failure') {
          throw StateError('Synchronous load failure');
        }
        return Future.value(svg);
      });
      await tester.pumpWidget(host('previous', previous));
      await tester.pumpAndSettle();
      await tester.pumpWidget(host('current', current));
      await tester.pumpAndSettle();
      expect(previous.reads, ['previous']);
      expect(current.reads, ['current']);
      expect(find.byType(SvgPicture), findsOneWidget);
      await tester.pumpWidget(host('sync-failure', current));
      await tester.pumpAndSettle();
      expect(current.reads, ['current', 'sync-failure']);
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

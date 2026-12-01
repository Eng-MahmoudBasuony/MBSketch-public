import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/custom_hand_preview_bytes.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/hand_gallery.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';

Finder memoryPreviews() => find.byWidgetPredicate(
  (widget) => widget is Image && widget.image is MemoryImage,
);
Uint8List displayedBytes(WidgetTester tester) =>
    (tester.widget<Image>(memoryPreviews()).image as MemoryImage).bytes;

Widget previewHost({
  required bool gallery,
  required String? source,
  required Future<Uint8List?> Function(String) decode,
  double width = 560,
  Brightness brightness = Brightness.light,
  int hand = 5,
}) => MaterialApp(
  theme: ThemeData(brightness: brightness, platform: TargetPlatform.macOS),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: gallery
            ? HandGallery(
                selected: hand,
                customHand: source,
                decodePreview: decode,
              )
            : HandSelectionCard(
                hand: hand,
                customHand: source,
                decodePreview: decode,
                onTap: () {},
              ),
      ),
    ),
  ),
);

void main() {
  final png = File('assets/branding/mbsketch-symbol.png').readAsBytesSync();
  for (final gallery in [true, false]) {
    final owner = gallery ? 'gallery' : 'selection card';
    testWidgets(
      '$owner decodes once per source and retains exact bytes across layout/theme rebuilds',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final requests = <String>[];
        final pending = Completer<Uint8List?>();
        Future<Uint8List?> decode(String value) {
          requests.add(value);
          return pending.future;
        }

        await tester.pumpWidget(
          previewHost(gallery: gallery, source: 'first', decode: decode),
        );
        expect(requests, ['first']);
        await tester.pumpWidget(
          previewHost(
            gallery: gallery,
            source: 'first',
            decode: decode,
            width: 420,
            brightness: Brightness.dark,
          ),
        );
        expect(requests, ['first']);
        pending.complete(png);
        await tester.pump();
        expect(memoryPreviews(), findsOneWidget);
        expect(identical(displayedBytes(tester), png), isTrue);
        await tester.pumpWidget(
          previewHost(
            gallery: gallery,
            source: 'first',
            decode: decode,
            width: 560,
          ),
        );
        await tester.pump();
        expect(requests, ['first']);
        expect(identical(displayedBytes(tester), png), isTrue);
        await tester.pumpWidget(
          previewHost(
            gallery: gallery,
            source: 'first',
            decode: decode,
            hand: 0,
          ),
        );
        await tester.pumpWidget(
          previewHost(
            gallery: gallery,
            source: 'first',
            decode: decode,
            hand: 5,
          ),
        );
        await tester.pump();
        expect(requests, ['first']);
        expect(identical(displayedBytes(tester), png), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      '$owner rejects obsolete source completion and clears removed image',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final requests = <String, Completer<Uint8List?>>{};
        final calls = <String>[];
        Future<Uint8List?> decode(String value) {
          calls.add(value);
          return (requests[value] = Completer<Uint8List?>()).future;
        }

        await tester.pumpWidget(
          previewHost(gallery: gallery, source: 'first', decode: decode),
        );
        await tester.pumpWidget(
          previewHost(gallery: gallery, source: 'second', decode: decode),
        );
        expect(memoryPreviews(), findsNothing);
        final newest = Uint8List.fromList(png);
        expect(calls, ['first', 'second']);
        requests['second']!.complete(newest);
        // Completion schedules a state update and then a render frame.
        await tester.pumpAndSettle();
        expect(identical(displayedBytes(tester), newest), isTrue);
        requests['first']!.complete(png);
        await tester.pumpAndSettle();
        expect(identical(displayedBytes(tester), newest), isTrue);
        await tester.pumpWidget(
          previewHost(gallery: gallery, source: null, decode: decode),
        );
        await tester.pump();
        expect(memoryPreviews(), findsNothing);
        expect(requests.keys, ['first', 'second']);
        expect(tester.takeException(), isNull);
      },
    );
    for (final fails in [true, false]) {
      testWidgets(
        '$owner ignores ${fails ? 'failed' : 'successful'} decoder completion after disposal',
        (tester) async {
          final pending = Completer<Uint8List?>();
          await tester.pumpWidget(
            previewHost(
              gallery: gallery,
              source: 'pending',
              decode: (_) => pending.future,
            ),
          );
          await tester.pumpWidget(const SizedBox());
          if (fails) {
            pending.completeError(StateError('late decoder failure'));
          } else {
            pending.complete(png);
          }
          await tester.pump();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  test('shared background decoder preserves PNG bytes and reports malformed Base64', () async {
    expect(await decodeHandPreviewBytes(base64Encode(png)), orderedEquals(png));
    expect(await decodeHandPreviewBytes('not valid base64!'), isNull);
  });
}

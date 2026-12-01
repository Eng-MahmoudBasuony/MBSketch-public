import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/application/processing/artwork_completion_pixels.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';
import 'package:xml/xml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'real occluded server and dialog preserve approved paths, render progressively and roundtrip independently',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'completion-fidelity-',
      );
      final store = ArtworkStore();
      addTearDown(() async {
        await store.dispose();
        await root.delete(recursive: true);
      });
      final vectorizer = LocalReferenceVectorizer(
        supportDirectory: root,
        preserveBackground: true,
      );
      for (final name in ['server', 'dialog']) {
        const fixtures = 'test/fixtures/artwork_completion';
        final source = await File('$fixtures/$name-before.png').readAsBytes();
        final proposal = await File('$fixtures/$name-proposal.png')
            .readAsBytes();
        final originalSvg = await File('$fixtures/$name-before.svg')
            .readAsString();
        final image = await decodeCompletionImage(source);
        final width = image.width, height = image.height;
        image.dispose();
        const region = Rect.fromLTWH(0, 0, 1, 1);
        final completed = await composeRepair(source, proposal, region);
        final patch = await repairAddition(source, completed);
        final traced = await vectorizer.trace(patch);
        final svg = appendLocalTraceRepair(originalSvg, traced);
        final beforePaths = XmlDocument.parse(originalSvg)
            .rootElement
            .childElements
            .where((e) => e.name.local == 'path')
            .map((e) => e.toXmlString())
            .toList();
        final afterPaths = XmlDocument.parse(svg).rootElement.childElements
            .where((e) => e.name.local == 'path')
            .map((e) => e.toXmlString())
            .toList();
        expect(afterPaths.take(beforePaths.length), beforePaths);
        final oldArt = await store.load(Graphic(svg: originalSvg)),
            newArt = await store.load(Graphic(svg: svg));
        final before = await oldArt.picture.toImage(width, height),
            after = await newArt.picture.toImage(width, height);
        final pngSource = await decodeCompletionImage(source);
        try {
          final protected = (await pngSource.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final a = (await before.toByteData(format: ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
          final b = (await after.toByteData(format: ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
          for (var p = 0; p < protected.length; p += 4) {
            if (protected[p + 3] != 0) {
              expect(
                b.sublist(p, p + 4),
                a.sublist(p, p + 4),
                reason: '$name protected pixel ${p ~/ 4}',
              );
            }
          }
        } finally {
          before.dispose();
          after.dispose();
          pngSource.dispose();
        }
        final marked = Rect.fromLTWH(.3, .45, .6, .5);
        final replaced = await composeRepair(
          source,
          proposal,
          marked,
          protectExisting: false,
        );
        final replacementSvg = appendLocalTraceRepair(
          originalSvg,
          await vectorizer.trace(
            await repairAddition(source, replaced, replaceRegion: marked),
          ),
          replaceRegion: marked,
        );
        final replacedArt = await store.load(Graphic(svg: replacementSvg));
        final originalFrame = await oldArt.picture.toImage(width, height),
            replacedFrame = await replacedArt.picture.toImage(width, height);
        try {
          final a = (await originalFrame.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final b = (await replacedFrame.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          for (var y = 0; y < height; y++) {
            for (var x = 0; x < width; x++) {
              if (!marked.contains(
                Offset((x + .5) / width, (y + .5) / height),
              )) {
                final p = (y * width + x) * 4;
                expect(
                  b.sublist(p, p + 4),
                  a.sublist(p, p + 4),
                  reason: '$name outside approved replacement $x,$y',
                );
              }
            }
          }
          expect(supportsLocalTraceRepair(replacementSvg, width, height), true);
          final repeated = appendLocalTraceRepair(
            replacementSvg,
            traced,
            replaceRegion: marked,
          );
          expect(supportsLocalTraceRepair(repeated, width, height), true);
        } finally {
          originalFrame.dispose();
          replacedFrame.dispose();
        }
        for (final variant in [(svg, completed), (replacementSvg, replaced)]) {
          final graphic = Graphic(
            id: name,
            svg: variant.$1,
            width: width.toDouble(),
            height: height.toDouble(),
            duration: 1,
            sourceJson: {
              'FlutterReferenceSource': {
                'png': base64Encode(variant.$2),
                'crop': [0, 0, 1, 1],
              },
            },
          );
          final project = DoodleProject(
            settings: const ProjectSettings(showBrand: false, hand: 4),
            scenes: [
              Scene(graphics: [graphic]),
            ],
          );
          final reopened = DoodleProject.decode(project.encode());
          expect(
            reopened.scenes.single.graphics.single.toJson(),
            graphic.toJson(),
          );
          final plan = await ProjectPlan.build(reopened, store);
          final renderer = DoodleRenderer(store);
          Future<Uint8List> render(double time, bool cached) async {
            final recorder = PictureRecorder();
            renderer.paintScene(
              Canvas(recorder),
              project.settings,
              plan.segments.single.plan,
              time,
              showHand: false,
              usePreviewCache: cached,
            );
            final picture = recorder.endRecording(),
                frame = await picture.toImage(960, 540);
            try {
              return (await frame.toByteData(format: ImageByteFormat.rawRgba))!
                  .buffer
                  .asUint8List();
            } finally {
              frame.dispose();
              picture.dispose();
            }
          }

          for (final time in [.25, .5, .75, 1.0]) {
            expect(
              await render(time, true),
              await render(time, false),
              reason: '$name frame $time',
            );
            final hand = (await store.load(graphic)).paintRevealPoint(time);
            expect(hand.dx.isFinite && hand.dy.isFinite, true);
          }
        }
      }
    },
    skip: !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

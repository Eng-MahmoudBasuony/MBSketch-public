import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';
import 'package:mbsketch/features/automation/domain/video_style.dart';

import 'style_reference.dart';

Future<ui.Image> card(VideoStyle style, ArtworkStore store) async {
  if (style.isReference) {
    final codec = await ui.instantiateImageCodec(
      await File(style.asset).readAsBytes(),
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
  final board = VideoStoryboard().build(DoodleProject(), [
    transferReference(style),
  ], style: style);
  final plan = await ProjectPlan.build(board, store);
  final image = await DoodleRenderer(store)
      .frame(plan, plan.duration - .25, scale: 1);
  await save(image, style.asset);
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render bundled style cards with the project renderer', () async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))).load();
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xff161923), ui.BlendMode.src);
    const width = 480, height = 270, gap = 14, columns = 3, caption = 44;
    for (final style in VideoStyle.values) {
      final image = await card(style, store);
      try {
        final x = (style.index % columns) * (width + gap) + gap;
        final y = (style.index ~/ columns) * (height + gap + caption) + gap;
        final box = ui.Rect.fromLTWH(
          x.toDouble(),
          y.toDouble(),
          width * 1.0,
          height * 1.0,
        );
        canvas.save();
        canvas.clipRRect(
          ui.RRect.fromRectAndRadius(box, const ui.Radius.circular(10)),
        );
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          box,
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        canvas.restore();
        final builder =
            ui.ParagraphBuilder(
                ui.ParagraphStyle(fontFamily: 'Inter', fontSize: 20),
              )
              ..pushStyle(ui.TextStyle(color: const ui.Color(0xff62e4c5)))
              ..addText('${(style.index + 1).toString().padLeft(2, "0")}   ')
              ..pushStyle(ui.TextStyle(color: const ui.Color(0xfff0f2fa)))
              ..addText(style.title);
        final label = builder.build()
          ..layout(const ui.ParagraphConstraints(width: 480));
        canvas.drawParagraph(label, box.bottomLeft + const ui.Offset(4, 10));
        label.dispose();
      } finally {
        image.dispose();
      }
    }
    final picture = recorder.endRecording();
    final gallery = await picture.toImage(
      columns * (width + gap) + gap,
      (VideoStyle.values.length / columns).ceil() * (height + gap + caption) +
          gap,
    );
    try {
      await save(gallery, VideoStyle.galleryAsset);
    } finally {
      gallery.dispose();
      picture.dispose();
    }
  });
}

Future<void> save(ui.Image image, String path) async {
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File(path).writeAsBytes(bytes!.buffer.asUint8List());
}

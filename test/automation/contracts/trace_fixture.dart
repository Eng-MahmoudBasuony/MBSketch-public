import 'dart:convert';
import 'dart:ui';

import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/storyboard_reference.dart';

Future<Graphic> traceFixture() async {
  final recorder = PictureRecorder();
  Canvas(recorder)
    ..drawColor(const Color(0xffffffff), BlendMode.src)
    ..drawRect(const Rect.fromLTWH(10, 5, 40, 18), Paint());
  final picture = recorder.endRecording();
  final image = await picture.toImage(96, 54);
  final bytes = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return StoryboardReference(
    'source',
    base64Encode(bytes!.buffer.asUint8List()),
  ).place(0, 0, 960, 540, 2);
}

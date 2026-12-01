import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  test(
    'complete project snapshots keep exact JSON and parsed-map decoding',
    () {
      final project = DoodleProject(
        title: 'درس عربي English',
        sourceJson: {
          'UnknownExtension': {
            'array': [1, true, 'preserved'],
          },
        },
        music: const AudioClip(
          name: 'original',
          data: 'AQID',
          trimStart: .25,
          trimEnd: 2,
          volume: .7,
        ),
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg><path d="M0 0L1 1"/></svg>',
                fontData: 'embedded-font',
                delay: .4,
                duration: 1.7,
              ),
            ],
            cameras: [CameraMove(start: .5, end: 1.5)],
          ),
        ],
      );
      final text = jsonEncode(project.toJson());
      expect(project.encode(), text);
      expect(DoodleProject.fromJson(jsonDecode(text)).encode(), text);
      expect(DoodleProject.decode(text).encode(), text);
    },
  );
  test('parsed-map decoding retains schema and project validation', () {
    for (final raw in <Map<String, dynamic>>[
      {},
      {'Scenes': [], 'FlutterSchema': 2},
    ]) {
      expect(() => DoodleProject.fromJson(raw), throwsFormatException);
      expect(
        () => DoodleProject.decode(jsonEncode(raw)),
        throwsFormatException,
      );
    }
  });
}

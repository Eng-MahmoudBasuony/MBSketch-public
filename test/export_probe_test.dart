import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'support/export_probe.dart';

void main() {
  test('frame probe ignores duplicate nested program and group streams', () {
    final output = jsonEncode({
      'programs': [
        {
          'streams': [
            {'codec_type': 'video', 'nb_frames': '999'},
          ],
        },
      ],
      'stream_groups': [
        {
          'streams': [
            {'codec_type': 'video', 'nb_frames': '37'},
          ],
        },
      ],
      'streams': [
        {'codec_type': 'data', 'nb_frames': '1'},
        {'codec_type': 'video', 'nb_frames': '37'},
      ],
    });
    expect(exportedVideoFrameCount(output), 37);
  });

  test('frame probe rejects unavailable, malformed and ambiguous counts', () {
    for (final count in [null, 'N/A', '37\n37', '37,37', 37]) {
      final output = jsonEncode({
        'streams': [
          {'codec_type': 'video', 'nb_frames': count},
        ],
      });
      expect(() => exportedVideoFrameCount(output), throwsFormatException);
    }
    expect(
      () => exportedVideoFrameCount(
        jsonEncode({
          'streams': [
            {'codec_type': 'video', 'nb_frames': '37'},
            {'codec_type': 'video', 'nb_frames': '38'},
          ],
        }),
      ),
      throwsStateError,
    );
  });
}

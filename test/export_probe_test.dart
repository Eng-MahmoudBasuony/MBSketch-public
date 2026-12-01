import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/mp4_encoding.dart';

import 'support/export_probe.dart';

void main() {
  test(
    'platform conversion declares matching frame and codec SDR metadata',
    () {
      const encoding = Mp4Encoding(videoKbps: 8000, audioKbps: 384);
      final args = encoding.videoArguments(30);
      final filters = args[args.indexOf('-vf') + 1].split(',');
      expect(filters, [
        'scale=out_color_matrix=bt709:out_range=tv',
        'setparams=range=limited:color_primaries=bt709:color_trc=bt709:colorspace=bt709',
      ]);
      expect(
        args[args.indexOf('-x264-params') + 1],
        'colorprim=bt709:transfer=bt709:colormatrix=bt709',
      );
      for (final flag in ['-color_primaries', '-color_trc', '-colorspace']) {
        expect(args[args.indexOf(flag) + 1], 'bt709');
      }
      expect(args[args.indexOf('-color_range') + 1], 'tv');
    },
  );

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

  test(
    'MP4 color probe reads bounded visual sample entries, including largesize',
    () {
      final bytes = _movie(_nclx(1, 1, 1), extended: true);
      expect(mp4AvcColorDescriptions(bytes), [
        (primaries: 1, transfer: 1, matrix: 1, fullRange: false),
      ]);
      // The exact contradictory C7 CI colr payload: nclx 0002 0002 0001 00.
      // A decoder merging the correct SPS can conceal these unknown values.
      expect(mp4AvcColorDescriptions(_movie(_nclx(2, 2, 1))), [
        (primaries: 2, transfer: 2, matrix: 1, fullRange: false),
      ]);
      expect(mp4AvcColorDescriptions(_movie(_nclx(1, 1, 1, full: true))), [
        (primaries: 1, transfer: 1, matrix: 1, fullRange: true),
      ]);
    },
  );

  test(
    'MP4 color probe ignores mdat payloads and rejects malformed boundaries',
    () {
      expect(
        mp4AvcColorDescriptions(_box('mdat', _movie(_nclx(1, 1, 1)))),
        isEmpty,
      );
      for (final bytes in [
        _movie(null),
        // Valid two-entry stsd: the untagged first description must not be
        // hidden by the tagged second description.
        _movie(null, entries: 2, secondColor: _nclx(1, 1, 1)),
        Uint8List.fromList([0, 0, 0, 100, ...ascii.encode('moov')]),
        Uint8List.fromList([0, 0, 0, 1, ...ascii.encode('moov')]),
        _movie(_nclx(1, 1, 1), entries: 2),
        _movie(_nclx(1, 1, 1), visualHeaderBytes: 77),
        _movie(Uint8List(3)),
      ]) {
        expect(() => mp4AvcColorDescriptions(bytes), throwsFormatException);
      }
    },
  );
}

Uint8List _nclx(int primaries, int transfer, int matrix, {bool full = false}) {
  final data = ByteData(11);
  data.setUint32(0, 0x6e636c78);
  data.setUint16(4, primaries);
  data.setUint16(6, transfer);
  data.setUint16(8, matrix);
  data.setUint8(10, full ? 0x80 : 0);
  return data.buffer.asUint8List();
}

Uint8List _movie(
  Uint8List? color, {
  bool extended = false,
  int entries = 1,
  int visualHeaderBytes = 78,
  Uint8List? secondColor,
}) {
  final stsd = ByteData(8)..setUint32(4, entries);
  Uint8List body = _box('stsd', [
    ...stsd.buffer.asUint8List(),
    ..._box('avc1', [
      ...Uint8List(visualHeaderBytes),
      if (color != null) ..._box('colr', color),
    ]),
    if (secondColor != null)
      ..._box('avc1', [...Uint8List(78), ..._box('colr', secondColor)]),
  ]);
  for (final type in ['stbl', 'minf', 'mdia', 'trak']) {
    body = _box(type, body);
  }
  return _box('moov', body, extended: extended);
}

Uint8List _box(String type, List<int> body, {bool extended = false}) {
  final header = ByteData(extended ? 16 : 8);
  header.setUint32(0, extended ? 1 : body.length + 8);
  if (extended) header.setUint64(8, body.length + 16);
  return Uint8List.fromList([
    ...header.buffer.asUint8List().take(4),
    ...ascii.encode(type),
    if (extended) ...header.buffer.asUint8List().skip(8),
    ...body,
  ]);
}

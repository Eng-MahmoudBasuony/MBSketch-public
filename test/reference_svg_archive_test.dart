import 'dart:convert';
import 'dart:ui';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reference_svg_archive.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';

void main() {
  test('SVG delivery retains source bytes, authoring order and normalized placement', () {
    final board = ReferenceBoard(
      id: 'board',
      title: 'شرح',
      prompt: 'unchanged',
      parts: const [
        ReferencePart(
          id: 'first',
          name: 'أول',
          crop: Rect.fromLTWH(.125, .25, .25, .5),
          svg: '<svg> أول </svg>',
          svgCandidate: '<svg>unapproved</svg>',
        ),
        ReferencePart(
          id: 'raster',
          name: 'Raster',
          crop: Rect.zero,
          image: 'original',
        ),
        ReferencePart(
          id: 'last',
          name: 'Last',
          crop: Rect.fromLTWH(.5, .5, .25, .125),
          svg: '<svg>last</svg>',
        ),
      ],
    );
    final original = jsonEncode(board.toJson());
    final delivery = ReferenceSvgArchive.fromBoard(board);
    final archive = ZipDecoder().decodeBytes(delivery.bytes);
    expect(archive.files.map((file) => file.name), [
      '01_element.svg',
      '03_element.svg',
      'placement.json',
    ]);
    expect(
      utf8.decode(archive.files.first.content as List<int>),
      '<svg> أول </svg>',
    );
    expect(jsonDecode(utf8.decode(archive.files.last.content as List<int>)), {
      'board': 'شرح',
      'coordinates': 'normalized, top-left',
      'elements': [
        {
          'file': '01_element.svg',
          'name': 'أول',
          'crop': [.125, .25, .25, .5],
        },
        {
          'file': '03_element.svg',
          'name': 'Last',
          'crop': [.5, .5, .25, .125],
        },
      ],
    });
    expect(jsonEncode(board.toJson()), original);
    expect(delivery.fileName, 'scene-svg-elements.zip');
  });
}

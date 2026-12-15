import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:mbsketch/core/document/domain/code_text.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_surfaces.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('new technical surfaces use flat intentional colours with unchanged local geometry', () {
    final svg = technicalSurfaceSvg(
      const Size(300, 180),
      fill: technicalPaper,
      stroke: technicalInk,
    );
    expect(svg, contains('width="300.0" height="180.0"'));
    expect(svg, contains('fill="#fcfcfa"'));
    expect(svg, contains('stroke="#263238"'));
    expect(svg, isNot(contains('Gradient')));
    expect(svg, isNot(contains('url(')));
  });
  test('connector routes reject degenerate and non-finite geometry', () {
    expect(
      () => technicalConnector(Offset.zero, Offset.zero, technicalInk),
      throwsArgumentError,
    );
    expect(
      () => technicalConnector(
        Offset.zero,
        const Offset(40, 20),
        technicalInk,
        via: [const Offset(double.nan, 0)],
      ),
      throwsArgumentError,
    );
    expect(
      () => technicalConnector(
        Offset.zero,
        const Offset(40, 20),
        technicalInk,
        arrival: Offset.zero,
      ),
      throwsArgumentError,
    );
  });
  for (final kind in ['file', 'code', 'error', 'device']) {
    test(
      '$kind refuses unsupported context without truncating content',
      () async {
        final data = jsonDecode(
          await File('test/fixtures/technical_boards/$kind.json')
              .readAsString(),
        ) as Map<String, dynamic>;
        if (kind == 'device') {
          data['action'] = 'Create a detailed task for the whole team';
        } else {
          final path =
              'lib/${List.filled(7, 'feature/').join()}presentation/main.dart';
          data['filename'] = path;
          if (kind == 'file') data['files'] = [path];
        }
        final art = ArtworkStore();
        addTearDown(art.dispose);
        await expectLater(
          TechnicalBoardComposer(art).compose(
            TechnicalBoard.fromJson(data),
            const Size(960, 540),
            active: () => true,
          ),
          throwsA(isA<TechnicalLayoutFailure>()),
        );
      },
    );
  }
  for (final kind in [
    'file',
    'code',
    'device',
    'error',
    'code_ar',
    'file_wide',
    'file_long_annotations',
    'file_reference',
    'device_reference',
    'error_repeated_token',
    'file_relative_path',
    'file_relative_path_tab',
    'code_context',
    'error_context',
    'device_context',
  ]) {
    test('$kind creates editable exact technical artwork with bounded geometry', () async {
      final json = jsonDecode(
        await File('test/fixtures/technical_boards/$kind.json').readAsString(),
      ) as Map<String, dynamic>;
      final art = ArtworkStore();
      addTearDown(art.dispose);
      late final Scene scene;
      try {
        scene = await TechnicalBoardComposer(art).compose(
          TechnicalBoard.fromJson(json),
          const Size(960, 540),
          active: () => true,
        );
      } on TechnicalLayoutFailure catch (error) {
        fail(
          'Fixture text ${error.content.substring(0, error.content.length.clamp(0, 80))}: available=${error.available}, required=${error.requiredSize}',
        );
      }
      expect(
        scene.graphics.map((g) => g.id).toSet().length,
        scene.graphics.length,
      );
      expect(scene.sourceJson[technicalBoardKey], {
        'version': 1,
        'kind': json['kind'],
        'origin': 'illustrative',
        'canvas': [960.0, 540.0],
      });
      for (final graphic in scene.graphics) {
        expect(graphic.rect.left, greaterThanOrEqualTo(0));
        expect(graphic.rect.top, greaterThanOrEqualTo(0));
        expect(graphic.rect.right, lessThanOrEqualTo(960));
        expect(graphic.rect.bottom, lessThanOrEqualTo(540));
        expect((await art.load(graphic)).warnings, isEmpty);
        expect(graphic.sourceJson.containsKey('FlutterRasterArtwork'), false);
      }
      if (json['filename'] != null) {
        expect(scene.graphics.any((g) => g.text == json['filename']), true);
      }
      if (json['kind'] == 'file') {
        for (final label in json['files'] as List) {
          expect(
            scene.graphics.any((g) => g.text == label),
            true,
            reason: 'Preserve each complete project-relative file label.',
          );
        }
        expect(scene.graphics.any((g) => g.text == json['filename']), true);
      }
      for (final key in ['source', 'output', 'diagnostic', 'before', 'after']) {
        if (json[key] == null) continue;
        final text = scene.graphics.singleWhere((g) => g.text == json[key]);
        expect(hasCodeTextLayout(text.sourceJson), true);
        expect(text.font, 'JetBrains Mono');
        expect(text.fontData, isNotEmpty);
        final intrinsic = await art.load(text);
        expect(
          text.fontSize * text.width / intrinsic.size.width / 2,
          greaterThanOrEqualTo(
            (kind == 'file_reference'
                    ? technicalContextCodePixelsAt480
                    : technicalCodePixelsAt480) -
                .01,
          ),
        );
      }
      if (json['kind'] == 'device') {
        expect(
          scene.graphics.where((g) => g.text == json['action']),
          hasLength(2),
          reason: 'The enlarged action must match the original button.',
        );
        expect(
          scene.graphics.where((g) => g.text == json['app']),
          hasLength(2),
        );
        for (final row in (json['rows'] as List).cast<Map>()) {
          final label = scene.graphics.singleWhere(
            (g) => g.text == row['label'],
          );
          final group = scene.graphics.where((g) => g.groupId == label.groupId);
          expect(
            group.where((g) => g.svg?.contains('stroke="#ffffff"') == true),
            hasLength(row['checked'] == true ? 2 : 0),
            reason: 'Checkbox state belongs to the input row, not its index.',
          );
        }
      }
      if (json['source'] != null) {
        final code = scene.graphics.singleWhere(
          (g) => g.text == json['source'],
        );
        final labels = [
          for (
            var line = 1;
            line <= (json['source'] as String).split('\n').length;
            line++
          )
            '$line',
        ].join('\n');
        final numbers = scene.graphics.singleWhere(
          (g) => g.groupId == code.groupId && g.text == labels,
        );
        expect(numbers.y, code.y);
        expect(
          numbers.height,
          closeTo(code.height, .001),
          reason: 'Every logical number must align with its source row, including scaled dense files.',
        );
        expect(
          scene.graphics.where((g) => g.groupId == code.groupId).last.id,
          code.id,
          reason: 'Source owns the final phrase-group pen window, not its line numbers.',
        );
      }
      if (kind == 'error_repeated_token') {
        for (final key in ['before', 'after']) {
          final source = scene.graphics.singleWhere((g) => g.text == json[key]);
          final emphasis = scene.graphics.singleWhere(
            (g) => g.name == 'Source emphasis' && g.rect.overlaps(source.rect),
          );
          expect(
            emphasis.rect.center.dy,
            closeTo(source.y + source.height * 2.5 / 3, .001),
            reason: 'Highlight the changed parameter, not its earlier comment occurrence.',
          );
        }
      }
      // Source and gutter lettering are equally protected. Inspect actual SVG
      // bodies and arrowheads, including routed and curved implementations.
      final protectedInk = <Rect>[];
      for (final source in scene.graphics.where(
        (g) => g.text != null && hasCodeTextLayout(g.sourceJson),
      )) {
        protectedInk.addAll(await _sourceInkRows(source, art));
      }
      for (final connector in scene.graphics.where(
        (g) => g.name == 'Connector' || g.name == 'سهم توضيحي',
      )) {
        for (final point in _connectorSamples(connector)) {
          expect(
            protectedInk.any((rect) => rect.inflate(1.5).contains(point)),
            false,
            reason:
                '$kind: connector body or head crosses source/line-number ink at $point.',
          );
        }
      }
      final project = DoodleProject(scenes: [scene]);
      final restored = DoodleProject.decode(project.encode());
      expect(
        jsonEncode(restored.toJson()) == jsonEncode(project.toJson()),
        true,
      );
      final plan = await ProjectPlan.build(project, art);
      final directory = Platform.environment['TECHNICAL_BOARD_REVIEW'];
      for (final fraction in [.3, .7, 1.0]) {
        Uint8List? expected;
        for (final preview in [true, false]) {
          final recorder = PictureRecorder();
          DoodleRenderer(art).paintProject(
            Canvas(recorder),
            const Size(480, 270),
            plan,
            plan.duration * fraction,
            hideHand: true,
            usePreviewCache: preview,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(480, 270);
          try {
            final rgba = (await image.toByteData())!.buffer.asUint8List();
            if (expected != null) expect(rgba, expected);
            expected = rgba;
            if (directory != null && preview) {
              await Directory(directory).create(recursive: true);
              final png = (await image.toByteData(format: ImageByteFormat.png))!
                  .buffer
                  .asUint8List();
              await File('$directory/$kind-$fraction-480.png')
                  .writeAsBytes(png);
            }
          } finally {
            image.dispose();
            picture.dispose();
          }
        }
      }
      if (directory != null) {
        await art.loadHands();
        for (final fraction in [.3, .7, 1.0]) {
          final image = await DoodleRenderer(art)
              .frame(plan, plan.duration * fraction, scale: 2, hideHand: false);
          try {
            final png = (await image.toByteData(format: ImageByteFormat.png))!
                .buffer
                .asUint8List();
            await File('$directory/$kind-$fraction-1920-hand.png')
                .writeAsBytes(png);
          } finally {
            image.dispose();
          }
        }
      }
    });
  }
}

/// Conservative per-row ink bounds exclude indentation while preserving all
/// real letters/digits. Metrics come from the shared code renderer and font.
Future<List<Rect>> _sourceInkRows(Graphic source, ArtworkStore art) async {
  final intrinsic = await art.load(source);
  final scale = source.width / intrinsic.size.width;
  final lines = source.text!.split('\n'), result = <Rect>[];
  final unit = await art.load(source.copyWith(text: 'x'));
  for (final entry in lines.indexed) {
    final line = entry.$2.trimRight();
    if (line.trimLeft().isEmpty) continue;
    final leading = line.substring(0, line.length - line.trimLeft().length);
    final prefix = await art.load(source.copyWith(text: '${leading}x'));
    final row = await art.load(source.copyWith(text: line));
    final indent = prefix.size.width - unit.size.width;
    result.add(
      Rect.fromLTWH(
        source.x + indent * scale,
        source.y + source.height * entry.$1 / lines.length,
        (row.size.width - indent) * scale,
        source.height / lines.length,
      ),
    );
  }
  return result;
}

/// Sample the actual composed SVG paths and arrowheads in document space,
/// independently of the placement and waypoint algorithms.
Iterable<Offset> _connectorSamples(Graphic graphic) sync* {
  final svg = graphic.svg!;
  final paths = <Path>[];
  for (final match in RegExp(r'<path d="([^"]+)"').allMatches(svg)) {
    paths.add(parseSvgPathData(match.group(1)!));
  }
  for (final match in RegExp(r'<polyline points="([^"]+)"').allMatches(svg)) {
    final pairs = match.group(1)!.split(' ');
    final path = Path();
    for (final entry in pairs.indexed) {
      final values = entry.$2.split(',').map(double.parse).toList();
      if (entry.$1 == 0) {
        path.moveTo(values[0], values[1]);
      } else {
        path.lineTo(values[0], values[1]);
      }
    }
    paths.add(path);
  }
  for (final path in paths) {
    for (final metric in path.computeMetrics()) {
      for (var distance = 0.0; distance <= metric.length; distance += 1) {
        yield graphic.rect.topLeft +
            metric.getTangentForOffset(distance)!.position;
      }
    }
  }
}

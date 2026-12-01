import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';

void main() {
  test(
    'stored graphic codec retains the pre-refactor compatibility corpus',
    () {
      final file = File('test/fixtures/graphic_model_contract.json');
      final corpus = jsonDecode(file.readAsStringSync()) as List;
      for (final row in corpus) {
        final input = Map<String, dynamic>.from(row['input']);
        final graphic = Graphic.fromJson(input);
        expect(jsonEncode(graphic.toJson()), jsonEncode(row['expected']));
        expect(Graphic.fromJson(graphic.toJson()).toJson(), graphic.toJson());
      }
    },
  );
  test('copies preserve identity, optional behavior, fonts and nullable clear contracts', () {
    final source = Graphic.fromJson({
      'FlutterId': 'source',
      'SVGText': '<svg/>',
      'RawText': 'العربية English',
      'GroupId': 'g',
      'FlutterFontData': 'font',
      'Custom': {
        'items': [1, 2],
      },
      'FlutterElementExit': const ElementExitSettings().toJson(),
    });
    final copy = source.copyWith(x: 3, clearGroup: true, clearFontData: true);
    expect(copy.id, source.id);
    expect(copy.sourceJson, same(source.sourceJson));
    expect(copy.text, source.text);
    expect(copy.svg, source.svg);
    expect(copy.groupId, isNull);
    expect(copy.fontData, isNull);
    expect(copy.languageFonts, same(source.languageFonts));
    expect(ElementExitSettings.of(copy), ElementExitSettings.of(source));
    expect(
      () => (copy.sourceJson['Custom']['items'] as List).add(3),
      throwsUnsupportedError,
    );
    expect(() => copy.formatRuns.clear(), throwsUnsupportedError);
  });
  test('non-finite numeric source values retain established fallbacks', () {
    final graphic = Graphic.fromJson({
      'FlutterId': 'bad',
      'X': double.nan,
      'Y': double.infinity,
      'Width': double.nan,
      'Duration': double.infinity,
      'SelectedColorHex': 'invalid',
    });
    expect(graphic.x, 0);
    expect(graphic.y, 0);
    expect(graphic.width, 100);
    expect(graphic.duration, 1);
    expect(graphic.color, 0xff000000);
  });
}

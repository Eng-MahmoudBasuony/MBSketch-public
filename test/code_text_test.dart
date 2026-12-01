import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/code_text.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/text/text_direction.dart';

import 'helpers/initialize_shaping.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeShaping);
  int? ink(CodeText code, String part) {
    final position = code.source.indexOf(part);
    expect(position, greaterThanOrEqualTo(0));
    return resolveTextRuns(code.source, code.runs)
        .firstWhere((r) => r.start <= position && r.start + r.length > position)
        .color;
  }

  test(
    'exact code and CRLF/indentation survive optional metadata and JSON',
    () {
      const source =
          'dependencies:\r\n\tcompany_ui:\r\n\t  path: ../company_ui\r\n';
      final code = CodeText(source, CodeLanguage.yaml);
      final graphic = Graphic(
        text: code.source,
        formatRuns: code.runs,
        sourceJson: code.metadata,
      );
      final restored = Graphic.fromJson(graphic.toJson());
      expect(restored.text, source);
      expect(
        restored.formatRuns.map((r) => r.toJson()),
        code.runs.map((r) => r.toJson()),
      );
      expect(hasCodeTextLayout(restored.sourceJson), true);
      final display = codeDisplayText(source, code.runs);
      expect(
        display.$1,
        'dependencies:\r\n    company_ui:\r\n      path: ../company_ui\r\n',
      );
      expect(
        display.$2.every(
          (r) => r.start >= 0 && r.start + r.length <= display.$1.length,
        ),
        true,
      );
    },
  );
  test('YAML colours mapping keys and comments conservatively, never URL fragments', () {
    const source =
        'dependencies:\r\n\tcompany_ui:\r\n  url: https://example.org/a#fragment\r\n  git: git@example.org:team/repo.git\r\n  ref: "release#one:two" # actual comment\r\n  description: \'Dart # code: value\'\r\n  enabled: true\r\n  count: 42\r\n';
    final code = CodeText(source, CodeLanguage.yaml);
    expect(ink(code, 'dependencies'), CodeText.keywordInk);
    expect(ink(code, 'company_ui'), CodeText.keywordInk);
    expect(ink(code, 'url'), CodeText.keywordInk);
    for (final part in ['https', '#fragment', 'git@example', 'team/repo']) {
      expect(ink(code, part), null, reason: part);
    }
    expect(ink(code, 'release#one'), CodeText.stringInk);
    expect(ink(code, '# actual'), CodeText.commentInk);
    expect(ink(code, 'Dart #'), CodeText.stringInk);
    expect(ink(code, 'true'), CodeText.valueInk);
    expect(ink(code, '42'), CodeText.valueInk);
    expect(code.source, source);
  });
  test(
    'Dart strings and nested comments do not become executable keywords',
    () {
      final code = CodeText(
        "// return false\n/* outer /* inner */ return */\nString x = r'if \$name';\nfinal y = '''return\ntrue''';\nreturn 42;",
        CodeLanguage.dart,
      );
      expect(ink(code, '// return'), CodeText.commentInk);
      expect(ink(code, 'inner'), CodeText.commentInk);
      expect(ink(code, 'String'), CodeText.keywordInk);
      expect(ink(code, 'if '), CodeText.stringInk);
      expect(ink(code, 'return\ntrue'), CodeText.stringInk);
      expect(ink(code, '42'), CodeText.valueInk);
      expect(
        code.runs.every((r) => r.start + r.length <= code.source.length),
        true,
      );
    },
  );
  test('LTR is explicit only on new code, normal Arabic retains RTL', () {
    final code = Graphic(
      text: '// تعليق عربي',
      sourceJson: CodeText('// تعليق عربي', CodeLanguage.dart).metadata,
    );
    expect(graphicParagraphDirection(code), TextDirection.ltr);
    expect(
      graphicParagraphDirection(Graphic(text: 'تعليق عربي')),
      TextDirection.rtl,
    );
    expect(
      hasCodeTextLayout({
        codeTextKey: {'version': 2, 'language': 'dart'},
      }),
      false,
    );
  });
  test(
    'monospaced geometry preserves leading spaces, tabs and blank lines',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final font = base64Encode(
        (await rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf')).buffer
            .asUint8List(),
      );
      Graphic graphic(String source) {
        final code = CodeText(source, CodeLanguage.dart);
        return Graphic(
          text: source,
          font: 'JetBrains Mono',
          fontData: font,
          fontSize: 32,
          sourceJson: code.metadata,
          formatRuns: code.runs,
        );
      }

      final unindented = await store.load(graphic('int x = 1;'));
      final indented = await store.load(graphic('    int x = 1;'));
      final tabbed = await store.load(graphic('\tint x = 1;'));
      expect(indented.size.width, greaterThan(unindented.size.width));
      expect(tabbed.size, indented.size);
      expect(
        tabbed.paths.map((p) => p.getBounds()),
        indented.paths.map((p) => p.getBounds()),
      );
      final blank = await store.load(graphic('\nint x = 1;\n'));
      expect(blank.size.height, closeTo(unindented.size.height * 3, .001));
      expect(blank.warnings, isEmpty);
      // Code layout belongs in cache identity, while legacy text remains tight.
      final old = graphic('    int x = 1;').copyWith(sourceJson: {});
      expect((await store.load(old)).size.width, lessThan(indented.size.width));
    },
  );
  test('Arabic code fallback retains monospace leading indentation and actual glyphs', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final mono = base64Encode(
      (await rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf')).buffer
          .asUint8List(),
    );
    const source =
        '// \u062a\u0639\u0644\u064a\u0642\n  // \u062a\u0639\u0644\u064a\u0642';
    final text = CodeText(source, CodeLanguage.dart);
    final graphic = Graphic(
      text: source,
      font: 'JetBrains Mono',
      fontData: mono,
      fontSize: 32,
      languageFonts: TextLanguageFonts(
        enabled: true,
        english: TextFontFace(name: 'JetBrains Mono', data: mono),
      ),
      sourceJson: text.metadata,
      formatRuns: text.runs,
    );
    final artwork = await store.load(graphic);
    expect(artwork.warnings, isEmpty);
    final bounds = artwork.metrics
        .map((m) => m.extractPath(0, m.length).getBounds())
        .where((r) => !r.isEmpty)
        .toList();
    final first = bounds
        .where((r) => r.center.dy < artwork.size.height / 2)
        .map((r) => r.left)
        .reduce((a, b) => a < b ? a : b);
    final second = bounds
        .where((r) => r.center.dy >= artwork.size.height / 2)
        .map((r) => r.left)
        .reduce((a, b) => a < b ? a : b);
    final base = Graphic(
      text: 'M',
      font: 'JetBrains Mono',
      fontData: mono,
      fontSize: 32,
      sourceJson: CodeText('M', CodeLanguage.plain).metadata,
    );
    final advance = (await store.load(base)).size.width;
    expect(second - first, closeTo(advance * 2, .02));
    expect(Graphic.fromJson(graphic.toJson()).text, source);
  });
  test(
    'new exact code reports an unsupported glyph instead of approving tofu',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final mono = base64Encode(
        (await rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf')).buffer
            .asUint8List(),
      );
      const source = "print('\u{1f984}');";
      final g = Graphic(
        text: source,
        font: 'JetBrains Mono',
        fontData: mono,
        sourceJson: CodeText(source, CodeLanguage.dart).metadata,
      );
      expect(
        (await store.load(g)).warnings,
        contains('The selected code font does not cover every character.'),
      );
      expect(g.text, source);
    },
  );
}

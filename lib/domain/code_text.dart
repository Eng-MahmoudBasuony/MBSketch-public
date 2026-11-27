import 'text_format.dart';

/// Opt-in metadata on new code text only. The editable Graphic.text remains the
/// sole source, so saved projects never carry a stale second copy of the code.
const codeTextKey = 'FlutterCodeText';

enum CodeLanguage { dart, yaml, plain }

const codeTabColumns = 4;

/// Expand visual tab stops without changing the saved editable source. Range
/// offsets are mapped from UTF-16 source positions to the display string.
(String, List<TextFormatRun>) codeDisplayText(
  String source,
  List<TextFormatRun> runs,
) {
  if (!source.contains('\t')) return (source, runs);
  final offsets = <int>[0];
  final output = StringBuffer();
  var column = 0, length = 0;
  for (var i = 0; i < source.length; i++) {
    final character = source[i];
    final display = character == '\t'
        ? ' ' * (codeTabColumns - column % codeTabColumns)
        : character;
    output.write(display);
    length += display.length;
    column = character == '\n' || character == '\r'
        ? 0
        : column + display.length;
    offsets.add(length);
  }
  return (
    output.toString(),
    [
      for (final run in runs)
        if (run.start >= 0 &&
            run.length > 0 &&
            run.start + run.length <= source.length)
          TextFormatRun(
            start: offsets[run.start],
            length: offsets[run.start + run.length] - offsets[run.start],
            bold: run.bold,
            italic: run.italic,
            underline: run.underline,
            strike: run.strike,
            color: run.color,
          ),
    ],
  );
}

bool hasCodeTextLayout(Map<String, dynamic> source) {
  final value = source[codeTextKey];
  return value is Map &&
      value['version'] == 1 &&
      CodeLanguage.values.any((language) => language.name == value['language']);
}

/// Lexical colour only; this never claims to compile or verify supplied code.
/// Syntax and diagnostics must come from the actual source/toolchain, not art.
class CodeText {
  CodeText(this.source, this.language) {
    if (source.isEmpty ||
        source.length > maxCodeCharacters ||
        source.contains('\u0000')) {
      throw const FormatException('Invalid code text');
    }
  }
  static const maxCodeCharacters = 12000;
  final String source;
  final CodeLanguage language;
  Map<String, dynamic> get metadata => {
    codeTextKey: {'version': 1, 'language': language.name},
  };

  // Document colours belong to this explicit technical composition, not the
  // editor's light/dark UI theme. Manual formatting remains authoritative.
  static const keywordInk = 0xff245ca6;
  static const stringInk = 0xffad3e3e;
  static const commentInk = 0xff637573;
  static const valueInk = 0xff287c61;

  List<TextFormatRun> get runs => switch (language) {
    CodeLanguage.dart => _dartRuns(),
    CodeLanguage.yaml => _yamlRuns(),
    CodeLanguage.plain => const [],
  };

  List<TextFormatRun> _dartRuns() {
    final result = <TextFormatRun>[];
    final tokens = RegExp(
      r'''//[^\r\n]*|/\*|(?:r)?["']|\b[A-Za-z_$][\w$]*\b|\b\d+(?:\.\d+)?\b''',
    );
    var cursor = 0;
    while (cursor < source.length) {
      final match = tokens.firstMatch(source.substring(cursor));
      if (match == null) break;
      final start = cursor + match.start;
      final token = match.group(0)!;
      var end = cursor + match.end;
      int? color;
      if (token.startsWith('//')) {
        color = commentInk;
      } else if (token == '/*') {
        var depth = 1;
        while (end < source.length && depth > 0) {
          if (source.startsWith('/*', end)) {
            depth++;
            end += 2;
          } else if (source.startsWith('*/', end)) {
            depth--;
            end += 2;
          } else {
            end++;
          }
        }
        color = commentInk;
      } else if (token.endsWith('"') || token.endsWith("'")) {
        final raw = token.startsWith('r');
        final quote = token.substring(token.length - 1);
        final triple = source.startsWith(quote * 3, end - 1);
        final delimiter = triple ? quote * 3 : quote;
        if (triple) end += 2;
        while (end < source.length) {
          if (source.startsWith(delimiter, end)) {
            end += delimiter.length;
            break;
          }
          if (!raw && source[end] == r'\') {
            end += 2;
          } else {
            end++;
          }
        }
        if (end > source.length) end = source.length;
        color = stringInk;
      } else if (_dartKeywords.contains(token)) {
        color = keywordInk;
      } else if (RegExp(r'^\d').hasMatch(token)) {
        color = valueInk;
      }
      if (color != null) {
        result.add(
          TextFormatRun(start: start, length: end - start, color: color),
        );
      }
      cursor = end;
    }
    return result;
  }

  List<TextFormatRun> _yamlRuns() {
    final result = <TextFormatRun>[];
    final key = RegExp(
      r'''^[ \t]*(?:-[ \t]+)?([A-Za-z_][\w.-]*|"(?:\\.|[^"\\])*"|'(?:''|[^'])*')[ \t]*:(?=[ \t\r]|$)''',
    );
    final values = RegExp(
      r'''#[^\r\n]*|"(?:\\.|[^"\\])*"|'(?:''|[^'])*'|\b(?:true|false|null|\d+(?:\.\d+)?)\b''',
    );
    var offset = 0;
    for (final line in source.split('\n')) {
      final mapping = key.firstMatch(line);
      var from = 0;
      if (mapping != null) {
        final name = mapping.group(1)!;
        final start = mapping.start + mapping.group(0)!.indexOf(name);
        result.add(
          TextFormatRun(
            start: offset + start,
            length: name.length,
            color: keywordInk,
          ),
        );
        from = mapping.end;
      }
      for (final match in values.allMatches(line, from)) {
        final value = match.group(0)!;
        final previous = match.start == 0 ? ' ' : line[match.start - 1];
        final separated = previous.trim().isEmpty;
        int? color;
        if (value.startsWith('#')) {
          // A '#' in a plain URL/scalar is literal, not a YAML comment.
          if (separated) color = commentInk;
        } else if (value.startsWith('"') || value.startsWith("'")) {
          if (separated || ':,[{'.contains(previous)) color = stringInk;
        } else {
          final next = match.end == line.length ? ' ' : line[match.end];
          if ((separated || ':,[{'.contains(previous)) &&
              (next.trim().isEmpty || ',]}'.contains(next))) {
            color = valueInk;
          }
        }
        if (color != null) {
          result.add(
            TextFormatRun(
              start: offset + match.start,
              length: value.length,
              color: color,
            ),
          );
        }
      }
      offset += line.length + 1;
    }
    return result;
  }
}

const _dartKeywords = {
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
  'String',
  'int',
  'double',
  'bool',
  'num',
  'Object',
  'List',
  'Map',
  'Set',
  'Future',
  'Stream',
};

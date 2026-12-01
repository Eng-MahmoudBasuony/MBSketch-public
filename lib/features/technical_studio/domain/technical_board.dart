import '../../../core/document/domain/code_text.dart';
import 'technical_board_geometry.dart';

import 'package:yaml/yaml.dart';

const technicalBoardKey = 'FlutterTechnicalBoard';
const technicalTeachingCapabilities =
    'Native technical composition supports exactly four kinds: a YAML file/editor '
    '(compact/wide about ${TechnicalFileLayout.compactSourceLineGuide} lines and 52 ASCII columns at 14px on a 480px frame, '
    'or coherent whole-file context around ${TechnicalFileLayout.contextSourceLineGuide} shorter lines at 12px, subject to actual measured fit), compact Dart code with output '
    '(about seven lines and 32 columns), a device screen with a readable action '
    'detail, and a diagnostic with before/after source. These use editable real '
    'text, not image lettering. Prefer connected file views and reuse the same '
    'file context when successive clauses explain its related fields; do not '
    'invent a separate native folder, server or repository diagram capability. '
    'Split complete teaching steps when needed without losing source, narration '
    'or time. Do not invent more boards just for keywords within the same '
    'configuration. General conceptual illustrations still use the existing '
    'reference-image studio and require its image backend; retain that path '
    'when an illustration is actually needed. Never change the meaning to avoid '
    'an unavailable capability or claim unsupported diagrams are native.';

/// A closed set of real teaching compositions. These are source descriptions,
/// not a second document/editor model; composition emits normal scene graphics.
class TechnicalBoard {
  TechnicalBoard({required this.title, required this.content});
  final String title;
  final TechnicalContent content;
  factory TechnicalBoard.fromJson(Map<String, dynamic> json) {
    final title = _label(json['title']);
    return TechnicalBoard(
      title: title,
      content: switch (json['kind']) {
        'file' => FileContent(
          _code(json['source'], CodeLanguage.yaml),
          _label(json['filename']),
          _labels(json['files'], 5),
          _annotations(json['annotations']),
        ),
        'code' => CodeOutputContent(
          _code(json['source'], CodeLanguage.dart),
          _label(json['filename']),
          _exact(json['output'], 500),
          _annotations(json['annotations']),
        ),
        'device' => DeviceContent(
          _label(json['app']),
          _label(json['section']),
          _taskRows(json['rows']),
          _label(json['action']),
          _label(json['explanation']),
        ),
        'error' => DiagnosticContent(
          _exact(json['diagnostic'], 1200),
          _label(json['filename']),
          _code(json['before'], CodeLanguage.dart),
          _code(json['after'], CodeLanguage.dart),
          _label(json['explanation']),
        ),
        _ => throw const FormatException('Invalid technical board'),
      },
    );
  }
}

sealed class TechnicalContent {
  const TechnicalContent();
  String get kind;
}

class FileContent extends TechnicalContent {
  FileContent(
    this.code,
    this.filename,
    List<String> files,
    List<CodeAnnotation> annotations,
  ) : files = List.unmodifiable(files),
      annotations = List.unmodifiable(annotations) {
    try {
      if (loadYaml(code.source) is! YamlMap) {
        throw const FormatException(
          'A configuration view needs valid YAML mapping source, not prose.',
        );
      }
    } on YamlException {
      throw const FormatException(
        'The supplied YAML source is invalid. Preserve valid source indentation and syntax.',
      );
    }
    _validateAnnotations(code, annotations);
  }
  final CodeText code;
  final String filename;
  final List<String> files;
  final List<CodeAnnotation> annotations;
  @override
  String get kind => 'file';
}

class CodeOutputContent extends TechnicalContent {
  CodeOutputContent(
    this.code,
    this.filename,
    this.output,
    List<CodeAnnotation> annotations,
  ) : annotations = List.unmodifiable(annotations) {
    _validateAnnotations(code, annotations);
  }
  final CodeText code;
  final String filename, output;
  final List<CodeAnnotation> annotations;
  @override
  String get kind => 'code';
}

class DeviceContent extends TechnicalContent {
  DeviceContent(
    this.app,
    this.section,
    List<TechnicalTaskRow> rows,
    this.action,
    this.explanation,
  ) : rows = List.unmodifiable(rows);
  final String app, section, action, explanation;
  final List<TechnicalTaskRow> rows;
  @override
  String get kind => 'device';
}

class TechnicalTaskRow {
  const TechnicalTaskRow(this.label, this.checked);
  final String label;
  final bool checked;
}

List<TechnicalTaskRow> _taskRows(dynamic value) {
  if (value is! List || value.isEmpty || value.length > 4) {
    throw const FormatException('Invalid device rows');
  }
  return [
    for (final row in value)
      if (row is Map && row['checked'] is bool)
        TechnicalTaskRow(_label(row['label']), row['checked'] as bool)
      else
        throw const FormatException('Invalid device row'),
  ];
}

class DiagnosticContent extends TechnicalContent {
  const DiagnosticContent(
    this.diagnostic,
    this.filename,
    this.before,
    this.after,
    this.explanation,
  );
  final String diagnostic, filename, explanation;
  final CodeText before, after;
  @override
  String get kind => 'error';
}

class CodeAnnotation {
  const CodeAnnotation(this.quote, this.label);
  final String quote, label;
}

/// Highlight one changed identifier only when the surrounding source matches.
/// Multi-line or structural changes keep their exact source without a guessed
/// token highlight. This is a diff, never an inferred explanation of an error.
({int beforeStart, int beforeLength, int afterStart, int afterLength})?
changedCodeIdentifier(String before, String after) {
  var start = 0;
  while (start < before.length &&
      start < after.length &&
      before[start] == after[start]) {
    start++;
  }
  if (start == before.length && start == after.length) return null;
  var suffix = 0;
  while (suffix < before.length - start &&
      suffix < after.length - start &&
      before[before.length - suffix - 1] == after[after.length - suffix - 1]) {
    suffix++;
  }
  var left = start,
      oldEnd = before.length - suffix,
      newEnd = after.length - suffix;
  final identifier = RegExp(r'[A-Za-z0-9_$]');
  while (left > 0 &&
      identifier.hasMatch(before[left - 1]) &&
      identifier.hasMatch(after[left - 1])) {
    left--;
  }
  while (oldEnd < before.length && identifier.hasMatch(before[oldEnd])) {
    oldEnd++;
  }
  while (newEnd < after.length && identifier.hasMatch(after[newEnd])) {
    newEnd++;
  }
  final oldWord = before.substring(left, oldEnd),
      newWord = after.substring(left, newEnd);
  final word = RegExp(r'^[A-Za-z_$][A-Za-z0-9_$]*$');
  if (!word.hasMatch(oldWord) ||
      !word.hasMatch(newWord) ||
      before.substring(0, left) != after.substring(0, left) ||
      before.substring(oldEnd) != after.substring(newEnd)) {
    return null;
  }
  return (
    beforeStart: left,
    beforeLength: oldWord.length,
    afterStart: left,
    afterLength: newWord.length,
  );
}

void _validateAnnotations(CodeText code, List<CodeAnnotation> annotations) {
  if (annotations.any(
    (a) =>
        a.quote.isEmpty ||
        !code.source.contains(a.quote) ||
        code.source.indexOf(a.quote) != code.source.lastIndexOf(a.quote) ||
        a.quote.contains('\n'),
  )) {
    throw const FormatException(
      'Annotation must identify one unique exact code occurrence',
    );
  }
}

String _label(dynamic value) {
  if (value is! String || value.trim().isEmpty || value.length > 120) {
    throw const FormatException('Invalid technical label');
  }
  return value.trim();
}

String _exact(dynamic value, int maximum) {
  if (value is! String ||
      value.isEmpty ||
      value.length > maximum ||
      value.contains('\u0000')) {
    throw const FormatException('Invalid technical source');
  }
  return value;
}

CodeText _code(dynamic value, CodeLanguage language) =>
    CodeText(_exact(value, CodeText.maxCodeCharacters), language);
List<String> _labels(dynamic value, int maximum) {
  if (value is! List || value.isEmpty || value.length > maximum) {
    throw const FormatException('Invalid technical labels');
  }
  return value.map(_label).toList();
}

List<CodeAnnotation> _annotations(dynamic value) {
  if (value is! List || value.length > 2) {
    throw const FormatException('Invalid code annotations');
  }
  return [
    for (final item in value)
      if (item is Map)
        CodeAnnotation(_exact(item['quote'], 120), _label(item['label']))
      else
        throw const FormatException('Invalid code annotation'),
  ];
}

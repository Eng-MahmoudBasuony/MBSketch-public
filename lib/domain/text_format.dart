/// Character offsets follow .NET/Flutter UTF-16 indexing.
class TextFormatRun {
  const TextFormatRun({
    required this.start,
    required this.length,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.color,
  });
  final int start, length;
  final bool bold, italic, underline, strike;

  /// Optional document ink; null inherits the text element's colour.
  final int? color;
  Map<String, dynamic> toJson() => {
    'Start': start,
    'Length': length,
    'IsBold': bold,
    'IsItalic': italic,
    'IsUnderline': underline,
    'IsStrikethrough': strike,
    if (color != null) 'FlutterColor': color,
  };
  factory TextFormatRun.fromJson(Map<String, dynamic> j) => TextFormatRun(
    start: (j['Start'] as num?)?.toInt() ?? 0,
    length: (j['Length'] as num?)?.toInt() ?? 0,
    bold: j['IsBold'] == true,
    italic: j['IsItalic'] == true,
    underline: j['IsUnderline'] == true,
    strike: j['IsStrikethrough'] == true,
    color: _textRunColor(j['FlutterColor']),
  );
}

bool sameTextShapeStyle(TextFormatRun a, TextFormatRun b) =>
    a.bold == b.bold &&
    a.italic == b.italic &&
    a.underline == b.underline &&
    a.strike == b.strike;

/// Colour cannot split shaping: doing so changes Arabic joining, ligatures and
/// kerning. A multi-character glyph takes the ink of its first source cluster;
/// the saved ranges remain intact for subsequent edits.
List<TextFormatRun> mergeTextShapeRuns(List<TextFormatRun> runs) {
  final result = <TextFormatRun>[];
  for (final run in runs) {
    if (result.isNotEmpty &&
        result.last.start + result.last.length == run.start &&
        sameTextShapeStyle(result.last, run)) {
      final previous = result.removeLast();
      result.add(
        TextFormatRun(
          start: previous.start,
          length: previous.length + run.length,
          bold: previous.bold,
          italic: previous.italic,
          underline: previous.underline,
          strike: previous.strike,
          color: previous.color,
        ),
      );
    } else {
      result.add(run);
    }
  }
  return result;
}

List<int> textRunInk(String text, List<TextFormatRun> resolved, int fallback) {
  final result = List<int>.filled(text.length, fallback);
  for (final run in resolved) {
    result.fillRange(run.start, run.start + run.length, run.color ?? fallback);
  }
  return result;
}

/// Later runs override earlier runs, including explicit false values.
List<TextFormatRun> resolveTextRuns(
  String text,
  List<TextFormatRun> runs, {
  bool bold = false,
  bool italic = false,
  bool underline = false,
  bool strike = false,
}) {
  final boundaries = <int>{0, text.length};
  for (final r in runs) {
    if (r.start < 0 || r.length <= 0 || r.start + r.length > text.length) {
      continue;
    }
    boundaries.addAll([r.start, r.start + r.length]);
  }
  // Never split a surrogate pair even in a malformed imported range.
  boundaries.removeWhere(
    (i) =>
        i > 0 &&
        i < text.length &&
        text.codeUnitAt(i) >= 0xdc00 &&
        text.codeUnitAt(i) <= 0xdfff &&
        text.codeUnitAt(i - 1) >= 0xd800 &&
        text.codeUnitAt(i - 1) <= 0xdbff,
  );
  final points = boundaries.toList()..sort();
  return [
    for (var i = 0; i + 1 < points.length; i++)
      (() {
        final from = points[i], to = points[i + 1];
        var chosen = TextFormatRun(
          start: from,
          length: to - from,
          bold: bold,
          italic: italic,
          underline: underline,
          strike: strike,
        );
        for (final r in runs) {
          if (r.start >= 0 &&
              r.length > 0 &&
              r.start + r.length <= text.length &&
              r.start <= from &&
              r.start + r.length >= to) {
            chosen = TextFormatRun(
              start: from,
              length: to - from,
              bold: r.bold,
              italic: r.italic,
              underline: r.underline,
              strike: r.strike,
              color: r.color,
            );
          }
        }
        return chosen;
      })(),
  ];
}

/// Retain unaffected formatting when text is inserted, removed or replaced.
List<TextFormatRun> rebaseTextRuns(
  String before,
  String after,
  List<TextFormatRun> runs,
) {
  var prefix = 0;
  while (prefix < before.length &&
      prefix < after.length &&
      before.codeUnitAt(prefix) == after.codeUnitAt(prefix)) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < before.length - prefix &&
      suffix < after.length - prefix &&
      before.codeUnitAt(before.length - 1 - suffix) ==
          after.codeUnitAt(after.length - 1 - suffix)) {
    suffix++;
  }
  final oldEnd = before.length - suffix,
      newEnd = after.length - suffix,
      delta = after.length - before.length;
  TextFormatRun slice(TextFormatRun r, int start, int length) => TextFormatRun(
    start: start,
    length: length,
    bold: r.bold,
    italic: r.italic,
    underline: r.underline,
    strike: r.strike,
    color: r.color,
  );
  final result = <TextFormatRun>[];
  for (final r in runs) {
    if (r.start < 0 || r.length <= 0 || r.start + r.length > before.length) {
      continue;
    }
    final end = r.start + r.length;
    if (r.start < prefix) {
      final e = end < prefix ? end : prefix;
      result.add(slice(r, r.start, e - r.start));
    }
    if (end > oldEnd) {
      final start = r.start > oldEnd ? r.start : oldEnd;
      result.add(slice(r, start + delta, end - start));
    }
    if (newEnd > prefix && r.start <= prefix && end > prefix) {
      result.add(slice(r, prefix, newEnd - prefix));
    }
  }
  return result;
}

int? _textRunColor(Object? value) {
  if (value == null) return null;
  if (value is! num ||
      !value.isFinite ||
      value != value.toInt() ||
      value < 0 ||
      value > 0xffffffff) {
    throw const FormatException('Invalid text colour');
  }
  return value.toInt();
}

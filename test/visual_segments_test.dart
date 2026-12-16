import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/text/visual_segments.dart';

void main() {
  testWidgets('mixed visual runs cover full UTF-16 text and preserve styles', (
    _,
  ) async {
    const line = 'عربي Flutter 🐦';
    const offset = 3;
    final runs = [
      const TextFormatRun(start: offset, length: 5),
      TextFormatRun(start: offset + 5, length: line.length - 5, bold: true),
    ];
    final segments = visualSegments(
      Graphic(text: line),
      line,
      offset,
      runs,
      false,
    );
    expect(
      segments.map((s) => s.left),
      orderedEquals(segments.map((s) => s.left).toList()..sort()),
    );
    final logical = segments.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    expect(logical.map((s) => line.substring(s.start, s.end)).join(), line);
    expect(logical.last.start, lessThanOrEqualTo(line.length - 2));
    for (final s in logical) {
      expect(s.style.bold, s.start >= 5);
      if (s.start < 5) expect(s.end, lessThanOrEqualTo(5));
    }
  });
}

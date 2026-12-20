import '../../../../core/document/domain/project.dart';
import '../drawing_style.dart';
import '../validated_path.dart';
import 'trace_part.dart';

/// A single subject. Its outline is drawn in authored order and the paint
/// pass shares the same local viewport, independent of adjacent subjects.
class StoryboardSketch {
  static const kind = 'sketch';
  static const maxStrokes = 6;
  static const maxFills = 32;
  static const maxPath = 1200;
  static const invalid = EditFailure('INVALID_SKETCH');

  static List<String> strokes(Map row) {
    final paths = row['strokes'];
    if (paths is! List || paths.isEmpty || paths.length > maxStrokes) {
      throw invalid;
    }
    return [for (final path in paths) _path(path, row, single: true)];
  }

  static String _path(dynamic value, Map row, {bool single = false}) {
    if (value is! String || value.length > maxPath) throw invalid;
    if (single &&
        ('M'.allMatches(value).length != 1 ||
            value.contains('Z') && !value.endsWith('Z'))) {
      throw invalid;
    }
    validatePath(value, row['width'].toDouble(), row['height'].toDouble());
    return value;
  }

  static TracePart guide(Map row) =>
      (name: row['value'] as String, paths: strokes(row));

  static Graphic build(
    Map row,
    String name,
    double x,
    double y,
    double w,
    double h,
    double seconds,
    String ink,
  ) {
    final fills = row['fills'];
    if (name.trim().isEmpty ||
        fills is! List ||
        fills.isEmpty ||
        fills.length > maxFills) {
      throw invalid;
    }
    final svg = StringBuffer(
      '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h" data-mbsketch-viewport="paint">',
    );
    for (final fill in fills) {
      if (fill is! Map ||
          fill.length != 2 ||
          fill['color'] is! String ||
          !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(fill['color'])) {
        throw invalid;
      }
      final d = _path(fill['path'], row);
      svg.write('<path d="$d" fill="${fill['color']}"/>');
    }
    for (final d in strokes(row)) {
      svg.write(
        '<path d="$d" stroke="$ink" fill="none" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/>',
      );
    }
    svg.write('</svg>');
    return Graphic(
      name: name,
      x: x,
      y: y,
      width: w,
      height: h,
      duration: seconds,
      svg: svg.toString(),
    );
  }
}

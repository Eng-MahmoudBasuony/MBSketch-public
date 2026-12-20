import 'video_style.dart';

/// Palette assignments are scoped to a single storyboard, across all scenes.
final class StoryboardInk {
  StoryboardInk(this.style, {this.pacePaths = false});
  final bool pacePaths;
  final InkStyle? style;
  final _roles = <String, int>{};
  String color(String input) {
    final palette = style?.palette;
    if (palette == null) return input;
    final role = _roles.putIfAbsent(input.toLowerCase(), () => _roles.length);
    return palette[role % palette.length];
  }

  // Only validated absolute commands enter here. Bow straight segments
  // without moving their endpoints or changing existing curves.
  String path(String input, double width, double height) {
    final bend = style?.bend ?? 0;
    if (bend == 0) return input;
    final tokens = input.split(RegExp(r'\s+'));
    final result = <String>[];
    double x = 0, y = 0, startX = 0, startY = 0;
    var direction = 1;
    for (var i = 0; i < tokens.length;) {
      final command = tokens[i++];
      if (command == 'Z') {
        result.add(command);
        x = startX;
        y = startY;
        continue;
      }
      final count = command == 'C'
          ? 6
          : command == 'Q'
          ? 4
          : 2;
      final end = i + count;
      final nx = double.parse(tokens[end - 2]),
          ny = double.parse(tokens[end - 1]);
      if (command == 'M') {
        startX = nx;
        startY = ny;
      }
      if (command == 'L') {
        final k = bend * direction;
        final cx = ((x + nx) / 2 - (ny - y) * k).clamp(0, width);
        final cy = ((y + ny) / 2 + (nx - x) * k).clamp(0, height);
        result.add('Q ${cx.toStringAsFixed(2)} ${cy.toStringAsFixed(2)}');
        direction = -direction;
      } else {
        result.add(command);
      }
      result.addAll(tokens.getRange(i, end));
      x = nx;
      y = ny;
      i = end;
    }
    return result.join(' ');
  }
}

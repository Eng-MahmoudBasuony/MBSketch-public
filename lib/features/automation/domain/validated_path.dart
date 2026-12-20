import 'drawing_style.dart';

// Absolute, whitespace-separated commands only. Never parse arbitrary SVG.
void validatePath(String value, double w, double h) {
  const invalid = EditFailure('INVALID_STORYBOARD');
  const counts = {'M': 2, 'L': 2, 'Q': 4, 'C': 6, 'Z': 0};
  final tokens = value.split(RegExp(r'\s+'));
  if (tokens.first != 'M') throw invalid;
  var drawn = false;
  for (var i = 0; i < tokens.length;) {
    final command = tokens[i++];
    final count = counts[command];
    if (count == null || i + count > tokens.length) throw invalid;
    if (command != 'M' && count > 0) drawn = true;
    for (var j = 0; j < count; j++) {
      final token = tokens[i++];
      if (!RegExp(r'^[0-9]{1,4}(\.[0-9]{1,3})?$').hasMatch(token) ||
          double.parse(token) > (j.isEven ? w : h)) {
        throw const EditFailure('INVALID_PATH_COORDINATE');
      }
    }
  }
  if (!drawn) throw invalid;
}

import '../tool/reference_svg/flutter_capture_test.dart' as reference;

void main() => reference.captureSvgReference(
  inputPath: 'tool/reference_svg/join-cases.json',
  outputPath: 'artifacts/svg-reference/flutter-joins.json',
  compareRepeatedVertices: true,
);

import '../tool/reference_svg/flutter_capture_test.dart' as reference;

void main() => reference.captureSvgReference(
  inputPath: 'tool/reference_svg/primitive-cases.json',
  outputPath: 'artifacts/svg-reference/flutter-primitives.json',
);

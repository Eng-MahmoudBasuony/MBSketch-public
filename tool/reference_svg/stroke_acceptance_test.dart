import 'acceptance_capture_test.dart';

void main() => captureAcceptance(
  root: 'tool/reference_svg/evidence/windows-34661193599',
  inputPath: 'tool/reference_svg/stroke-acceptance-cases.json',
  outputPath: 'artifacts/svg-reference/acceptance/stroke-measurements.json',
  verify: true,
);

import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'reference_studio_test.dart' as helpers;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bundled SVG helper executes within the macOS app sandbox',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'svg-sandbox-fixture-',
      );
      try {
        final input = File('${temporary.path}/input.png');
        await input.writeAsBytes(await helpers.png(const Color(0xff2874a6)));
        final result = await Process.run('/usr/bin/python3', [
          'tool/check_svg_helper_sandbox.py',
          input.path,
        ]);
        expect(
          result.exitCode,
          0,
          reason: '${result.stdout}\n${result.stderr}',
        );
        expect(result.stdout, contains('SANDBOX_VECTOR_PATHS_OK'));
      } finally {
        await temporary.delete(recursive: true);
      }
    },
    skip: !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

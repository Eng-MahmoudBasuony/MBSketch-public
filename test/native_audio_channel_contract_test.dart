import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Darwin production dispatcher replies once for duration, transport and error requests',
    () async {
      final result = await Process.run('python3', [
        'tool/verify_darwin_channel_contract.py',
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(
        result.stdout.toString(),
        contains('single-response contract passed'),
      );
    },
    skip:
        !Platform.isMacOS || !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
}

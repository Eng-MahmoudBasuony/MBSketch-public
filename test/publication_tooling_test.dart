import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'native bundle configuration preserves tracking dependencies and integrity',
    () async {
      final result = await Process.run('python3', [
        '-m',
        'unittest',
        'discover',
        '-s',
        'tool/video_annotation',
        '-p',
        'test_bundle_native_tools.py',
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    },
    // The native bundle utility uses POSIX file locks; it is not a Windows tool.
    skip: Platform.isWindows,
  );
  test(
    'historical QA preparation requires an explicit source before writes',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'mbsketch-tool-input-',
      );
      try {
        final output = Directory('${temp.path}/output');
        final missing = await Process.run('python3', [
          'tool/profiling/prepare_text_focus_resize_qa.py',
          '--output',
          output.path,
        ]);
        expect(missing.exitCode, 2);
        expect(missing.stderr.toString(), contains('--source'));
        expect(output.existsSync(), false);
        final invalid = await Process.run('python3', [
          'tool/profiling/prepare_text_focus_resize_qa.py',
          '--output',
          output.path,
          '--source',
          '${temp.path}/absent-checkout',
        ]);
        expect(invalid.exitCode, isNot(0));
        expect(
          invalid.stderr.toString(),
          isNot(contains('required: --source')),
        );
        expect(output.existsSync(), false);
      } finally {
        await temp.delete(recursive: true);
      }
    },
  );
}

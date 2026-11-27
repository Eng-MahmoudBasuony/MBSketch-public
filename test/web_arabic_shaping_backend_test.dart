import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bundled Web HarfBuzz shapes Arabic into weighted vector outlines', () async {
    final result = await Process.run(
      'node',
      ['tool/verify_web_arabic_shaping.mjs'],
      workingDirectory: Directory.current.path,
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final payload = jsonDecode(result.stdout as String) as Map<String, dynamic>;
    expect(payload['vectorOutlines'], isTrue);
    expect(payload['boldOutlinesDiffer'], isTrue);
    expect(
      payload['joinedWidth'] as num,
      lessThan(payload['separatedWidth'] as num),
    );
  });
}

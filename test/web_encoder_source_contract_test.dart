import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('vendoring FFmpeg cannot revert frame rate, shared audio or platform policy', () {
    expect(
      File('tool/web_encoder/bridge.js').readAsStringSync(),
      File('web/encoder_bridge.js').readAsStringSync(),
      reason: 'vendor.sh copies this bridge into web; keep both entry points on the same source contract',
    );
  });
}

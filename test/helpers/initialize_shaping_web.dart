@JS()
library;

import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

@JS('eval')
external JSAny? _evaluate(JSString script);
@JS('fetch')
external JSPromise<_Response> _fetch(JSString url);

@JS()
extension type _Response(JSObject _) implements JSObject {
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

/// Browser tests use the same unmodified bridge/WASM and bundled font bytes as
/// the application. The controlled server exposes only those public assets.
Future<void> initializeShaping() async {
  const url = String.fromEnvironment('TEXT_SHAPING_BRIDGE_URL');
  if (!url.startsWith('http://127.0.0.1:')) {
    throw StateError(
      'Run tool/verify_technical_web.py for browser shaping tests.',
    );
  }
  final origin = Uri.parse(url).origin;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (!path.startsWith('assets/fonts/') ||
            !path.endsWith('.ttf') ||
            path.contains('..')) {
          throw StateError('Unexpected text-test asset request');
        }
        final response = await _fetch('$origin/$path'.toJS).toDart;
        final buffer = await response.arrayBuffer().toDart;
        return ByteData.view(buffer.toDart);
      });
  final loading = _evaluate(
    '''(async () => {
    await import(${jsonEncode(url)});
    const response = await fetch(${jsonEncode('$origin/assets/fonts/NotoSansArabic.ttf')});
    const bytes = new Uint8Array(await response.arrayBuffer());
    return await globalThis.mbShapeText('warmup', bytes, 'لا', 'rtl', 2048, 400);
  })()'''
        .toJS,
  ) as JSPromise<JSAny?>;
  await loading.toDart.timeout(const Duration(seconds: 15));
}

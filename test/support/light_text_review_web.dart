import 'dart:convert';
import 'dart:typed_data';

Future<Map<String, dynamic>> lightTextFixture(String name) async {
  // The verifier passes the unchanged canonical JSON fixtures to Chrome.
  const encoded = String.fromEnvironment('TECHNICAL_REVEAL_FIXTURES');
  return (jsonDecode(encoded) as Map<String, dynamic>)[name]
      as Map<String, dynamic>;
}

Future<void> saveLightTextCapture(String name, Uint8List bytes) async {}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

Future<Map<String, dynamic>> lightTextFixture(String name) async {
  final root =
      Platform.environment['TECHNICAL_REVEAL_FIXTURE_ROOT'] ??
      'test/fixtures/technical_boards';
  return jsonDecode(await File('$root/$name.json').readAsString())
      as Map<String, dynamic>;
}

Future<void> saveLightTextCapture(String name, Uint8List bytes) async {
  final directory = Platform.environment['LIGHT_TEXT_REVIEW'];
  if (directory == null) return;
  await Directory(directory).create(recursive: true);
  await File('$directory/$name.png').writeAsBytes(bytes);
}

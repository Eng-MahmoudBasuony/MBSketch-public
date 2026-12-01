import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

String _key(String id) => 'mbsketch.saved-font.bytes.$id';

Future<Uint8List?> readSavedFont(String id) async {
  final value = await SharedPreferencesAsync().getString(_key(id));
  return value == null ? null : base64Decode(value);
}

Future<void> writeSavedFont(String id, Uint8List bytes) =>
    SharedPreferencesAsync().setString(_key(id), base64Encode(bytes));

Future<void> deleteSavedFont(String id) =>
    SharedPreferencesAsync().remove(_key(id));

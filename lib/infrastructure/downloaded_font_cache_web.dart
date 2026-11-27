import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

Future<Uint8List?> readDownloadedFont(String id) async {
  final value = await SharedPreferencesAsync().getString('mbsketch.font.$id');
  return value == null ? null : base64Decode(value);
}

Future<void> writeDownloadedFont(String id, Uint8List bytes) =>
    SharedPreferencesAsync().setString(
      'mbsketch.font.$id',
      base64Encode(bytes),
    );

import 'package:flutter/services.dart';

Future<Uint8List> readWritingSoundAsset(String id) async {
  final data = await rootBundle.load('assets/sounds/writing_$id.wav');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

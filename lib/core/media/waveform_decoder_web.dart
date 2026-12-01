import 'dart:js_interop';
import 'dart:convert';

import '../rendering/waveform.dart';

@JS('mbsketchDecodeWaveform')
external JSPromise<JSString> _decode(JSString encoded);
Future<Waveform> decodeWaveform(String encoded) async {
  final json = jsonDecode(
    (await _decode(encoded.toJS).toDart).toDart,
  ) as Map<String, dynamic>;
  return Waveform(
    (json['peaks'] as List).cast<num>().map((n) => n.toDouble()),
    (json['duration'] as num).toDouble(),
  );
}

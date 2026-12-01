import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Bundled pencil is the approved clean recording with unchanged timing',
    () async {
      final asset = await rootBundle.load('assets/sounds/writing_pencil.wav');
      final bytes = asset.buffer.asUint8List(
        asset.offsetInBytes,
        asset.lengthInBytes,
      );
      expect(
        sha256.convert(bytes).toString(),
        '100019debce6c273624cc9b72ceea0d5f78ed1942375b19036e380ccd4561fa2',
      );
      final data = ByteData.sublistView(bytes);
      expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
      expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');
      expect(data.getUint16(20, Endian.little), 1);
      expect(data.getUint16(22, Endian.little), 1);
      expect(data.getUint32(24, Endian.little), 48000);
      expect(data.getUint16(34, Endian.little), 16);
      expect(ascii.decode(bytes.sublist(36, 40)), 'data');
      final samples = data.getUint32(40, Endian.little) ~/ 2;
      expect(samples, 575490);
      var energy = 0.0, real = 0.0, imaginary = 0.0;
      for (var i = 0; i < samples; i++) {
        final sample = data.getInt16(44 + i * 2, Endian.little) / 32768;
        expect(sample.abs(), lessThan(.5));
        energy += sample * sample;
        real += sample * math.cos(math.pi * i / 2);
        imaginary += sample * math.sin(math.pi * i / 2);
      }
      final rms = math.sqrt(energy / samples);
      expect(
        rms,
        greaterThan(.001),
        reason: 'The writing texture must not be silenced',
      );
      final tone = 2 * math.sqrt(real * real + imaginary * imaginary) / samples;
      expect(
        tone / rms,
        lessThan(.001),
        reason: 'The original 12 kHz whistle must not return',
      );
      final clip = await BuiltInTemplates.suggestedMusic(
        BuiltInTemplates.dartAsyncGenerators,
      );
      expect(base64Decode(clip!.data), bytes);
      expect(clip.name, 'writing_pencil.wav');
      expect(clip.drawingOnly, isTrue);
      expect(clip.volume, .22);
    },
  );
}

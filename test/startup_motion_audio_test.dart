import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_intro_audio.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mbsketch/startup-pencil');
  test(
    'native preparation stays silent until motion; mute and close retire it',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final calls = <MethodCall>[];
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      final audio = StartupIntroAudio(
        loadSource: (_) async => DeviceFileSource('/test.wav'),
      );
      try {
        await audio.startPencil();
        expect(calls.map((c) => c.method), ['prepare', 'motion']);
        expect((calls.last.arguments as Map)['volume'], 0);
        audio.updatePencilMotion(.5);
        // First positive update can be coalesced with the preparation pulse.
        await Future<void>.delayed(const Duration(milliseconds: 70));
        audio.updatePencilMotion(.5);
        await Future<void>.delayed(Duration.zero);
        expect((calls.last.arguments as Map)['volume'], closeTo(.09, .001));
        audio.updatePencilMotion(0);
        await Future<void>.delayed(Duration.zero);
        expect((calls.last.arguments as Map)['volume'], 0);
        await audio.setEnabled(false);
        final count = calls.length;
        audio.updatePencilMotion(1);
        await Future<void>.delayed(Duration.zero);
        expect(calls.length, count);
        expect(calls.last.method, 'stop');
      } finally {
        await audio.dispose();
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}

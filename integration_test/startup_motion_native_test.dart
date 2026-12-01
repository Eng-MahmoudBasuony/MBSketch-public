
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/startup/data/startup_intro_audio.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('native pencil watchdog silences a blocked Dart isolate', (
    tester,
  ) async {
    const channel = MethodChannel('mbsketch/startup-pencil');
    final sound = StartupIntroAudio();
    try {
      await sound.startPencil();
      await Future<void>.delayed(const Duration(milliseconds: 70));
      sound.updatePencilMotion(.5);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final moving = (await channel.invokeMapMethod<String, dynamic>(
        'status',
      ))!;
      expect(moving['playing'], true);
      expect(moving['volume'] as num, greaterThan(0));
      final blocked = Stopwatch()..start();
      while (blocked.elapsedMilliseconds < 500) {}
      final stalled = (await channel.invokeMapMethod<String, dynamic>(
        'status',
      ))!;
      expect(stalled['playing'], false);
      expect(stalled['volume'], 0);
      expect(
        stalled['staleStops'] as num,
        greaterThan(moving['staleStops'] as num),
      );
      sound.updatePencilMotion(.25);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(
        (await channel.invokeMapMethod<String, dynamic>('status'))!['playing'],
        true,
      );
      await sound.setEnabled(false);
      sound.updatePencilMotion(1);
      expect(
        (await channel.invokeMapMethod<String, dynamic>('status'))!['playing'],
        false,
      );
    } finally {
      await sound.dispose();
    }
    expect(
      (await channel.invokeMapMethod<String, dynamic>('status'))!['playing'],
      false,
    );
  });
}

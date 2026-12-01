import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_audio/presentation/preset_picker/audio_preset_dialog.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('sound cards select separately from preview $direction', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showDialog<String>(
                    context: context,
                    builder: (_) => Directionality(
                      textDirection: direction,
                      child: const AudioPresetDialog(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Preview sound'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Soft writing'));
      await tester.pumpAndSettle();
      expect(result, 'soft');
      expect(tester.takeException(), isNull);
    });
  }
}

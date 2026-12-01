import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_settings_content.dart';

void main() {
  testWidgets(
    'audio controls show trim feedback and removal remains available',
    (tester) async {
      var removed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                width: 320,
                child: AudioSettingsContent(
                  name: 'very-long-narration-file-for-scene.wav',
                  start: 3,
                  end: 2,
                  volume: .5,
                  onStart: (_) {},
                  onEnd: (_) {},
                  onVolume: (_) {},
                  onRemove: () => removed = true,
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        find.text('Audio trim end must follow its start.'),
        findsOneWidget,
      );
      expect(find.text('50%'), findsOneWidget);
      await tester.ensureVisible(find.text('Remove audio'));
      await tester.tap(find.text('Remove audio'));
      expect(removed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_decode.dart';
import 'package:mbsketch/features/project_files/data/project_importer.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native background import preserves large portable projects', (
    tester,
  ) async {
    final source = DoodleProject(
      title: 'العربية / English',
      scenes: [
        Scene(
          graphics: [
            Graphic(id: 'from', text: 'العربية', delay: .3, duration: 1.2),
            Graphic(id: 'to', text: 'English', x: 160, y: 90),
            Graphic(
              sourceJson: const {
                'FlutterConnection': {
                  'from': 'from',
                  'to': 'to',
                  'arrow': true,
                },
              },
            ),
          ],
          voiceover: const AudioClip(name: 'voice', data: 'retained-bytes'),
        ),
      ],
    );
    final json = source.toJson()
      ..['PreservedMetadata'] = 'x' * (projectDecodeInlineLimit + 1);
    final encoded = jsonEncode(json);
    final result = await importProject(encoded, (_) async => null);
    expect(result.warnings, isEmpty);
    expect(result.project.toJson(), json);
    expect(result.project.scenes.single.voiceover!.data, 'retained-bytes');
  });
}

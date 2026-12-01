import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/data/project_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test(
    'macOS atomic update receives exact destination and expected content',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'updateProject');
            expect(call.arguments, {
              'path': '/مشروع.mbsketch',
              'expected': 'old',
              'contents': 'new',
            });
            return null;
          });
      await updateProjectFile('/مشروع.mbsketch', 'old', 'new');
    },
    skip: !Platform.isMacOS,
  );

  test(
    'native conflict or write failure propagates without claiming success',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'project_conflict');
          });
      await expectLater(
        updateProjectFile('/project.mbsketch', 'old', 'new'),
        throwsA(isA<PlatformException>()),
      );
    },
    skip: !Platform.isMacOS,
  );
}

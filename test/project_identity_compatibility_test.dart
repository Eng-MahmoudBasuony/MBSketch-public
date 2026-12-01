import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('QA templates instantiate the current MBSketch application', () {
    final templates = Directory('tool/profiling')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.template'));
    var applicationTemplates = 0;
    for (final template in templates) {
      final source = template.readAsStringSync();
      expect(source, isNot(contains('OpenDoodlerApp')), reason: template.path);
      if (source.contains('MBSketchApp')) applicationTemplates++;
    }
    expect(applicationTemplates, greaterThan(0));
  });

  test(
    'invalid document identifies MBSketch without changing format validation',
    () {
      expect(
        () => DoodleProject.decode('{}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'This is not an MBSketch project.',
          ),
        ),
      );
    },
  );
  test('product naming keeps existing recovery and recent-project storage readable', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    final original = DoodleProject(
      title: 'مشروع محفوظ',
      sourceJson: {
        'FutureField': {'preserved': true},
      },
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'opendoodler.recovery': original.encode(),
          'opendoodler.recent': '[${original.encode()}]',
        });
    try {
      final store = ProjectStore();
      expect((await store.recovery())!.toJson(), original.toJson());
      expect((await store.recent()).single.toJson(), original.toJson());
      final updated = original.copyWith(title: 'Updated / مُعدّل');
      await store.autosave(updated);
      expect((await ProjectStore().recovery())!.toJson(), updated.toJson());
      expect((await store.recent()).single.toJson(), original.toJson());
    } finally {
      SharedPreferencesAsyncPlatform.instance = previous;
    }
  });
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('worker startup reads preserve recovery, recent order, templates and source fields', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    final project = DoodleProject(
      title: 'شرح Hosted',
      scenes: [
        Scene(
          graphics: [
            Graphic(
              name: 'hosted',
              svg: '<svg><path d="M0 0L2 2"/></svg>',
              delay: .25,
              duration: 1.2,
            ),
          ],
        ),
      ],
    );
    final raw = project.toJson()
      ..['UnrelatedLegacyField'] = {
        'preserve': true,
        'opaque': 'x' * (128 * 1024),
      };
    final text = jsonEncode(raw);
    final templateText = jsonEncode(
      project.scenes.map((s) => s.toJson()).toList(),
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'opendoodler.recovery': text,
          'opendoodler.recent': jsonEncode([
            raw,
            {...raw, 'FlutterId': 'second'},
          ]),
          'opendoodler.templates': templateText,
        });
    try {
      final store = ProjectStore();
      expect(
        (await store.recovery())!.encode(),
        DoodleProject.decode(text).encode(),
      );
      final recent = await store.recent();
      expect(recent.map((p) => p.id), [project.id, 'second']);
      expect(recent.first.encode(), DoodleProject.decode(text).encode());
      expect(
        (await store.templates()).map((s) => s.toJson()).toList(),
        (jsonDecode(templateText) as List)
            .map((j) => Scene.fromJson(j).toJson())
            .toList(),
      );
      expect(await store.prefs.getString('opendoodler.recovery'), text);
    } finally {
      SharedPreferencesAsyncPlatform.instance = previous;
    }
  });
  test(
    'large voice backups, trim, music and manual timing survive worker reads',
    () async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      final clip = AudioClip(
        name: 'voice.wav',
        data: base64Encode(List<int>.filled(70000, 0)),
        volume: .7,
        trimStart: .25,
        trimEnd: 2,
        beforeLeveling: const AudioClip(name: 'original.m4a', data: 'AQID'),
      );
      final scene = Scene(
        sourceJson: {
          'ManualSyncLocks': {'element': true},
        },
        graphics: [
          Graphic(
            id: 'element',
            text: 'Hosted إصدار',
            delay: .4,
            duration: 1.3,
          ),
        ],
        audioClips: [
          SceneAudioClip(
            id: 'voice',
            clip: clip,
            start: .75,
            sourceDuration: 3,
          ),
        ],
      );
      final project = DoodleProject(
        scenes: [scene],
        music: const AudioClip(name: 'music.wav', data: 'BAUG', volume: .3),
      );
      final text = project.encode(), templates = jsonEncode([scene.toJson()]);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'opendoodler.recovery': text,
            'opendoodler.recent': jsonEncode([project.toJson()]),
            'opendoodler.templates': templates,
          });
      try {
        final store = ProjectStore();
        final expected = DoodleProject.decode(text).encode();
        expect((await store.recovery())!.encode(), expected);
        expect((await store.recent()).single.encode(), expected);
        expect(
          (await store.templates()).single.toJson(),
          Scene.fromJson((jsonDecode(templates) as List).single).toJson(),
        );
        expect(await store.prefs.getString('opendoodler.templates'), templates);
      } finally {
        SharedPreferencesAsyncPlatform.instance = previous;
      }
    },
  );
  test('worker reads retain null defaults and corrupt-file errors', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    try {
      final store = ProjectStore();
      expect(await store.recovery(), isNull);
      expect(await store.recent(), isEmpty);
      expect(await store.templates(), isEmpty);
      await store.prefs.setString('opendoodler.recovery', '{bad');
      await expectLater(store.recovery(), throwsFormatException);
      await store.prefs.setString('opendoodler.recent', '{bad');
      await expectLater(store.recent(), throwsFormatException);
      await store.prefs.setString('opendoodler.templates', '{bad');
      await expectLater(store.templates(), throwsFormatException);
    } finally {
      SharedPreferencesAsyncPlatform.instance = previous;
    }
  });
}

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test(
    'recent opens current file after restart and retains update destination',
    () async {
      final cached = DoodleProject(title: 'Old title');
      final disk = cached.copyWith(title: 'Current title العربية');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect((call.arguments as Map)['path'], '/lesson.mbsketch');
            if (call.method == 'readProject') return disk.encode();
            expect(call.method, 'rememberProject');
            return null;
          });
      await ProjectStore().remember(cached, path: '/lesson.mbsketch');
      final restarted = ProjectStore();
      final opened = await restarted.openRecent(
        (await restarted.recent()).single,
      );
      expect(opened.title, disk.title);
      expect(restarted.openedPath, '/lesson.mbsketch');
      expect(restarted.openedContents, disk.encode());
    },
    skip: !Platform.isMacOS,
  );

  test('recent reopen shares only matching payloads and never substitutes stale guarded contents for a fresh file', () async {
    final media = 'recent-media-' * 6000;
    final old = DoodleProject(
      title: 'Cached',
      scenes: [
        Scene(graphics: [Graphic(svg: media)]),
      ],
    );
    var disk = old.encode();
    var reads = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'readProject') {
            reads++;
            return disk;
          }
          return null;
        });
    final store = ProjectStore();
    await store.remember(old, path: '/shared.mbsketch');
    final known = disk;
    final first = await store.openRecent(
      old,
      knownContents: known,
      shareMediaFrom: old,
    );
    expect(identical(store.openedContents, known), true);
    expect(
      identical(
        first.scenes.first.graphics.single.svg,
        old.scenes.first.graphics.single.svg,
      ),
      true,
    );
    disk = old.copyWith(title: 'Fresh from disk').encode();
    final next = await store.openRecent(
      old,
      knownContents: known,
      shareMediaFrom: old,
    );
    expect(next.title, 'Fresh from disk');
    expect(store.openedContents, disk);
    expect(reads, 2);
    disk = '{invalid JSON';
    expect(
      (await store.openRecent(
        old,
        knownContents: known,
        shareMediaFrom: old,
      )).encode(),
      old.encode(),
    );
    expect(store.openedPath, isNull);
    expect(store.importWarnings, isNotEmpty);
  }, skip: !Platform.isMacOS);

  test('legacy recent stays detached and missing file preserves cached data safely', () async {
    final cached = DoodleProject(title: 'Recoverable');
    final store = ProjectStore();
    await store.remember(cached);
    expect((await store.openRecent(cached)).encode(), cached.encode());
    expect(store.openedPath, isNull);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: 'unavailable'),
        );
    await store.remember(cached, path: '/missing.mbsketch');
    expect((await store.openRecent(cached)).encode(), cached.encode());
    expect(store.openedPath, isNull);
    expect(store.importWarnings, isNotEmpty);
  });

  test(
    'different document at recent path cannot become an overwrite target',
    () async {
      final cached = DoodleProject();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async =>
                call.method == 'readProject' ? DoodleProject().encode() : null,
          );
      final store = ProjectStore();
      await store.remember(cached, path: '/replaced.mbsketch');
      expect((await store.openRecent(cached)).id, cached.id);
      expect(store.openedPath, isNull);
      expect(store.openedContents, isNull);
      expect(store.importWarnings, isNotEmpty);
    },
    skip: !Platform.isMacOS,
  );
}

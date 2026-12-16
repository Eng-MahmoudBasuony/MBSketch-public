import 'dart:async';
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
      expect(opened.project.title, disk.title);
      expect(opened.path, '/lesson.mbsketch');
      expect(opened.contents, disk.encode());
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
    expect(identical(first.contents, known), true);
    expect(
      identical(
        first.project.scenes.first.graphics.single.svg,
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
    expect(next.project.title, 'Fresh from disk');
    expect(next.contents, disk);
    expect(reads, 2);
    disk = '{invalid JSON';
    final fallback = await store.openRecent(
      old,
      knownContents: known,
      shareMediaFrom: old,
    );
    expect(fallback.project.encode(), old.encode());
    expect(fallback.path, isNull);
    expect(fallback.warnings, isNotEmpty);
  }, skip: !Platform.isMacOS);

  test('legacy recent stays detached and missing file preserves cached data safely', () async {
    final cached = DoodleProject(title: 'Recoverable');
    final store = ProjectStore();
    await store.remember(cached);
    final detached = await store.openRecent(cached);
    expect(detached.project.encode(), cached.encode());
    expect(detached.path, isNull);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => throw PlatformException(code: 'unavailable'),
        );
    await store.remember(cached, path: '/missing.mbsketch');
    final fallback = await store.openRecent(cached);
    expect(fallback.project.encode(), cached.encode());
    expect(fallback.path, isNull);
    expect(fallback.warnings, isNotEmpty);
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
      final fallback = await store.openRecent(cached);
      expect(fallback.project.id, cached.id);
      expect(fallback.path, isNull);
      expect(fallback.contents, isNull);
      expect(fallback.warnings, isNotEmpty);
    },
    skip: !Platform.isMacOS,
  );
  test('late fallback must not inherit another project save path', () async {
    final a = DoodleProject(title: 'A'), b = DoodleProject(title: 'B');
    final started = Completer<void>(), go = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'readProject') return null;
          if ((call.arguments as Map)['path'] == '/A.mbsketch') {
            started.complete();
            await go.future;
            throw PlatformException(code: 'missing');
          }
          return b.encode();
        });
    final store = ProjectStore();
    await store.remember(a, path: '/A.mbsketch');
    await store.remember(b, path: '/B.mbsketch');
    final pending = store.openRecent(a);
    await started.future.timeout(const Duration(seconds: 3));

    final second = await store.openRecent(b);
    expect(second.project.id, b.id);
    expect(second.path, '/B.mbsketch');
    go.complete();
    final first = await pending;
    expect(first.project.id, a.id);
    expect(first.warnings, isNotEmpty);
    expect(first.path, isNull);
    expect(first.contents, isNull);
    expect(second.contents, b.encode());
  }, skip: !Platform.isMacOS);
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _Preferences extends InMemorySharedPreferencesAsync {
  _Preferences() : super.empty();
  bool failNextRecentWrite = false;

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (key == 'opendoodler.recent' && failNextRecentWrite) {
      failNextRecentWrite = false;
      throw StateError('recent write rejected');
    }
    return super.setString(key, value, options);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  late _Preferences prefs;
  setUp(() {
    final previous = SharedPreferencesAsyncPlatform.instance;
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
    prefs = _Preferences();
    SharedPreferencesAsyncPlatform.instance = prefs;
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  for (final sameId in [true, false]) {
    test(
      'bookmark completion retains ordered recent saves with same ID $sameId',
      () async {
        final entered = Completer<void>();
        final release = Completer<void>();
        final calls = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              expect(call.method, 'rememberProject');
              final path = (call.arguments as Map)['path'] as String;
              calls.add(path);
              if (path == '/A.mbsketch') {
                entered.complete();
                await release.future;
              }
              return null;
            });
        final store = ProjectStore();
        final a = DoodleProject(title: 'Older');
        final b = sameId
            ? a.copyWith(title: 'Newer')
            : DoodleProject(title: 'Other project');
        final first = store.remember(a, path: '/A.mbsketch');
        await entered.future;
        final second = store.remember(b, path: '/B.mbsketch');
        await Future<void>.delayed(Duration.zero);
        expect(calls, ['/A.mbsketch']);
        release.complete();
        await Future.wait([first, second]);
        final recent = await store.recent();
        expect(recent.map((p) => p.title), [b.title, if (!sameId) a.title]);
        expect(await store.recentProjectPath(b.id), '/B.mbsketch');
        expect(calls, ['/A.mbsketch', '/B.mbsketch']);
      },
      skip: !Platform.isMacOS,
    );
  }

  test(
    'manual recent list change follows pending bookmark and captures its input',
    () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            entered.complete();
            await release.future;
            return null;
          });
      final store = ProjectStore();
      final a = DoodleProject(title: 'Saved');
      final b = DoodleProject(title: 'Manual');
      final first = store.remember(a, path: '/A.mbsketch');
      await entered.future;
      final requested = [b];
      final second = store.writeRecentProjects(requested, reorder: true);
      requested.clear();
      release.complete();
      await Future.wait([first, second]);
      expect((await store.recent()).map((p) => p.id), [b.id]);
      expect(await store.prefs.getBool('mbsketch.recent.manualOrder'), true);
    },
    skip: !Platform.isMacOS,
  );

  test(
    'recent write error reaches caller without blocking later mutations',
    () async {
      final store = ProjectStore();
      prefs.failNextRecentWrite = true;
      final first = store.remember(DoodleProject(title: 'Rejected'));
      final failure = expectLater(first, throwsStateError);
      final b = DoodleProject(title: 'Retained');
      final second = store.remember(b);
      await failure;
      await second;
      expect((await store.recent()).map((p) => p.id), [b.id]);
    },
  );
}

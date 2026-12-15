import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/project_files/presentation/recent_projects/recent_projects_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_file.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:mbsketch/features/home/presentation/home/widgets/recent_projects.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _FailingPreferences extends InMemorySharedPreferencesAsync {
  _FailingPreferences() : super.empty();
  bool fail = false;
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (fail && key == 'opendoodler.recent') throw StateError('write rejected');
    return super.setString(key, value, options);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null);
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  RecentProjectsCubit controller(ProjectStore store) => RecentProjectsCubit(
    read: store.recent,
    write: store.writeRecentProjects,
    path: store.recentProjectPath,
  );

  test('card drop resolves current IDs and ignores missing targets', () async {
    final a = DoodleProject(id: 'a', scenes: [Scene()]);
    final b = DoodleProject(id: 'b', scenes: [Scene()]);
    final c = DoodleProject(id: 'c', scenes: [Scene()]);
    var list = [a, b, c];
    var writes = 0;
    final cubit = RecentProjectsCubit(
      read: () async => list,
      path: (_) async => null,
      write: (items, {bool reorder = false}) async {
        expect(reorder, isTrue);
        writes++;
        list = items;
      },
    );
    addTearDown(cubit.close);
    await cubit.load();
    list = [c, a, b];
    await cubit.load();
    expect(await cubit.reorderById('a', 'c'), isTrue);
    expect(cubit.state.projects, [a, c, b]);
    expect(await cubit.reorderById('a', 'missing'), isFalse);
    expect(await cubit.reorderById('a', 'a'), isFalse);
    expect(writes, 1);
  });

  for (final payloadSize in [0, 130000]) {
    test(
      'recent cache preserves full immutable snapshots and external changes at payload $payloadSize',
      () async {
        final store = ProjectStore();
        final extension = <String, dynamic>{
          'nested': [
            <String, dynamic>{'value': 'preserved'},
          ],
        };
        final p = DoodleProject(
          sourceJson: {
            'FutureExtension': extension,
            'UnrecognizedLargePayload': 'عربي \u0001 English ' * payloadSize,
          },
          title: 'عربي English',
          music: const AudioClip(
            name: 'Original',
            data: 'original-bytes',
            volume: .7,
          ),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg>embedded artwork</svg>',
                  fontData: 'embedded-font',
                ),
              ],
            ),
          ],
        );
        final expected = p.encode();
        final originalRecentJSON = jsonEncode([p.toJson()]);
        await store.remember(p);
        expect(
          await store.prefs.getString('opendoodler.recent'),
          originalRecentJSON,
        );
        (extension['nested'] as List).clear();
        final a = await store.recent();
        expect(a.single.encode(), expected);
        expect(
          () => (a.single.sourceJson['FutureExtension']['nested'] as List)
              .clear(),
          throwsUnsupportedError,
        );
        final b = await store.recent();
        expect(
          identical(a.single, b.single),
          true,
          reason: 'unchanged complete snapshots need no second decode',
        );
        a.clear();
        expect((await store.recent()).single.encode(), expected);
        expect((await ProjectStore().recent()).single.encode(), expected);
        final external = DoodleProject(title: 'Externally updated');
        await store.prefs.setString(
          'opendoodler.recent',
          jsonEncode([external.toJson()]),
        );
        expect((await store.recent()).single.id, external.id);
        await store.prefs.setString('opendoodler.recent', 'invalid');
        await expectLater(store.recent(), throwsFormatException);
        await store.prefs.remove('opendoodler.recent');
        expect(await store.recent(), isEmpty);
      },
    );
  }

  test(
    'failed recent writes keep the last successful complete snapshot',
    () async {
      final prefs = _FailingPreferences();
      SharedPreferencesAsyncPlatform.instance = prefs;
      final store = ProjectStore();
      final original = DoodleProject(title: 'Original');
      await store.remember(original);
      final contents = await store.prefs.getString('opendoodler.recent');
      prefs.fail = true;
      await expectLater(
        store.remember(original.copyWith(title: 'Rejected')),
        throwsStateError,
      );
      expect(await store.prefs.getString('opendoodler.recent'), contents);
      expect((await store.recent()).single.title, 'Original');
      prefs.fail = false;
      await store.remember(original.copyWith(title: 'Retried'));
      expect((await store.recent()).single.title, 'Retried');
    },
  );

  test(
    'recent cache respects persisted limit and legacy ID generation',
    () async {
      final store = ProjectStore();
      final projects = List.generate(10, (i) => DoodleProject(title: '$i'));
      await store.writeRecentProjects(projects);
      expect((await store.recent()).length, 8);
      await store.prefs.setString(
        'opendoodler.recent',
        jsonEncode(projects.map((p) => p.toJson()).toList()),
      );
      expect(
        (await store.recent()).length,
        10,
        reason: 'external lists are not silently truncated',
      );
      final legacy = projects.first.toJson()..remove('FlutterId');
      await store.prefs.setString('opendoodler.recent', jsonEncode([legacy]));
      final first = (await store.recent()).single.id;
      expect((await store.recent()).single.id, isNot(first));
    },
  );

  test(
    'legacy MRU coexists with persistent manual order and updated snapshots',
    () async {
      final store = ProjectStore();
      final a = DoodleProject(title: 'A'), b = DoodleProject(title: 'B');
      await store.remember(a);
      await store.remember(b);
      await store.remember(a);
      expect((await store.recent()).map((p) => p.id), [a.id, b.id]);
      final cubit = controller(store);
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.reorder(0, 1);
      final restarted = ProjectStore();
      await restarted.remember(a.copyWith(title: 'Updated'));
      expect((await restarted.recent()).map((p) => p.title), ['B', 'Updated']);
      final c = DoodleProject(title: 'C');
      await restarted.remember(c);
      expect((await restarted.recent()).map((p) => p.id), [c.id, b.id, a.id]);
    },
  );

  test(
    'remove, clear and undo preserve files, paths, recovery and newer changes',
    () async {
      final dir = await Directory.systemTemp.createTemp('recent-projects-test');
      addTearDown(() => dir.delete(recursive: true));
      final store = ProjectStore();
      final a = DoodleProject(title: 'A'), b = DoodleProject(title: 'B');
      final file = File('${dir.path}/A.mbsketch');
      await file.writeAsString(a.encode());
      await store.remember(a, path: file.path);
      await store.remember(b);
      await store.autosave(a);
      final cubit = controller(store);
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.remove(a.id);
      expect(cubit.state.projects.single.id, b.id);
      await store.remember(b.copyWith(title: 'New B'));
      await cubit.undo();
      expect(cubit.state.projects.map((p) => p.title), ['New B', 'A']);
      await cubit.remove(null);
      expect(await ProjectStore().recent(), isEmpty);
      expect(await file.readAsString(), a.encode());
      expect(await store.recentProjectPath(a.id), file.path);
      expect((await store.recovery())!.encode(), a.encode());
      final c = DoodleProject(title: 'C');
      await store.remember(c);
      await cubit.undo();
      expect(cubit.state.projects.map((p) => p.title), ['C', 'New B', 'A']);
    },
  );

  test('failed writes retain list; optional path failures do not undo successful writes', () async {
    final a = DoodleProject();
    var stored = [a];
    var fail = true;
    final cubit = RecentProjectsCubit(
      read: () async => stored,
      write: (items, {bool reorder = false}) async {
        if (fail) throw StateError('disk');
        stored = items;
      },
      path: (_) async => throw StateError('metadata'),
    );
    addTearDown(cubit.close);
    expect(await cubit.load(), isTrue);
    expect(cubit.state.paths, isEmpty);
    expect(await cubit.remove(a.id), isFalse);
    expect(cubit.state.projects.single.id, a.id);
    expect(cubit.state.error, isNotEmpty);
    fail = false;
    expect(await cubit.remove(a.id), isTrue);
    expect(cubit.state.projects, isEmpty);
    expect(await cubit.undo(), isTrue);
    expect(cubit.state.projects.single.id, a.id);
  });

  test(
    'busy operations are bounded and late completion after close is safe',
    () async {
      final gate = Completer<void>();
      final cubit = RecentProjectsCubit(
        read: () async => [DoodleProject()],
        write: (_, {bool reorder = false}) => gate.future,
        path: (_) async => null,
      );
      await cubit.load();
      final pending = cubit.remove(null);
      expect(cubit.state.busy, isTrue);
      expect(await cubit.reorder(0, 0), isFalse);
      await cubit.close();
      gate.complete();
      expect(await pending, isFalse);
    },
  );

  test(
    'Finder uses the existing native bridge and propagates missing-file errors',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'revealProject');
            expect(call.arguments, {'path': '/مشاريع/lesson.mbsketch'});
            throw PlatformException(code: 'project_missing');
          });
      expect(canRevealProjectFile, isTrue);
      await expectLater(
        revealProjectFile('/مشاريع/lesson.mbsketch'),
        throwsA(isA<PlatformException>()),
      );
    },
    skip: !Platform.isMacOS,
  );

  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'recent actions and undo in $language $brightness at narrow width',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final store = ProjectStore();
          final a = DoodleProject(title: 'Lesson A'),
              b = DoodleProject(title: 'Lesson B');
          await store.remember(a, path: '/lesson.mbsketch');
          await store.remember(b);
          final cubit = controller(store);
          addTearDown(cubit.close);
          await cubit.load();
          var opens = 0;
          String? revealed;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RecentProjects(
                    cubit: cubit,
                    canReveal: true,
                    onOpen: (_) async {
                      opens++;
                    },
                    onReveal: (path) async {
                      revealed = path;
                    },
                  ),
                ),
              ),
            ),
          );
          final ar = language == 'ar';
          Future<void> menu(int index) async {
            await tester.tap(find.byIcon(Icons.more_horiz).at(index));
            await tester.pumpAndSettle();
          }

          await menu(1);
          expect(opens, 0);
          await tester.tap(
            find.text(ar ? 'إظهار في Finder' : 'Show in Finder'),
          );
          await tester.pumpAndSettle();
          expect(revealed, '/lesson.mbsketch');
          await menu(1);
          await tester.tap(
            find.text(ar ? 'إزالة من القائمة' : 'Remove from recents'),
          );
          await tester.pumpAndSettle();
          expect(cubit.state.projects.single.id, b.id);
          await tester.tap(find.text(ar ? 'تراجع' : 'Undo'));
          await tester.pumpAndSettle();
          expect(cubit.state.projects.map((p) => p.id), [b.id, a.id]);
          await menu(0);
          await tester.tap(find.text(ar ? 'نقل لأسفل' : 'Move down'));
          await tester.pumpAndSettle();
          expect(cubit.state.projects.map((p) => p.id), [a.id, b.id]);
          final grip = find.byIcon(Icons.drag_indicator).first;
          final gesture = await tester.startGesture(tester.getCenter(grip));
          await gesture.moveBy(const Offset(0, 20));
          await tester.pump();
          await gesture.moveBy(const Offset(0, 60));
          await tester.pump(const Duration(milliseconds: 300));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(cubit.state.projects.map((p) => p.id), [b.id, a.id]);
          await tester.tap(
            find.byTooltip(
              ar ? 'مسح قائمة المشاريع الأخيرة' : 'Clear recent projects',
            ),
          );
          await tester.pumpAndSettle();
          expect(cubit.state.projects, isEmpty);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}

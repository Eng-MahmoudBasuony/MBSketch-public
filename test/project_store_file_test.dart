import 'dart:async';
import 'dart:io';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/presentation/project_save/project_save_cubit.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _CountedProject extends DoodleProject {
  int encodings = 0;
  @override
  String encode() {
    encodings++;
    return super.encode();
  }
}

class _DelayedBookmarks extends ProjectStore {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> remember(DoodleProject project, {String? path}) async {
    if (project.title != 'A') return;
    entered.complete();
    await release.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  String? selectedPath;
  const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
  setUp(() async {
    folder = await Directory.systemTemp.createTemp('mbsketch-picker-');
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final previous = FilePickerPlatform.instance;
    FilePickerPlatform.instance = FilePickerDarwin();
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    selectedPath = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'rememberProject') return null;
          if (call.method == 'save') return selectedPath;
          return selectedPath == null
              ? null
              : [
                  {
                    'name': selectedPath!.split('/').last,
                    'path': selectedPath!,
                    'size': 1,
                  },
                ];
        });
    addTearDown(() async {
      FilePickerPlatform.instance = previous;
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await folder.delete(recursive: true);
    });
  });

  test(
    'save owner and native picker encode an embedded snapshot only once',
    () async {
      final project = _CountedProject();
      final store = ProjectStore();
      final cubit = ProjectSaveCubit(
        saveNew: store.savePrepared,
        update: (_, _, _) async {},
      );
      addTearDown(cubit.close);
      selectedPath = '${folder.path}/prepared.mbsketch';
      expect(await cubit.save(project), true);
      expect(project.encodings, 1);
      expect(await File(selectedPath!).readAsString(), cubit.state.contents);
      expect(cubit.state.path, selectedPath);
      selectedPath = null;
      expect(await cubit.save(project, asCopy: true), false);
      expect(project.encodings, 2);
      expect(cubit.state.path, '${folder.path}/prepared.mbsketch');
    },
  );

  test('fresh picker contents are always read; only exact saved text and equal immutable media can be shared', () async {
    final media = 'embedded-media-' * 6000;
    final project = DoodleProject(
      title: 'عربي / English',
      scenes: [
        Scene(graphics: [Graphic(svg: media)]),
      ],
    );
    final contents = project.encode();
    final store = ProjectStore();
    selectedPath = '${folder.path}/shared.mbsketch';
    await File(selectedPath!).writeAsString(contents);
    final opened = await store.open(
      knownContents: contents,
      shareMediaFrom: project,
    );
    expect(opened!.project.encode(), contents);
    expect(identical(opened.contents, contents), true);
    expect(
      identical(
        opened.project.scenes.first.graphics.single.svg,
        project.scenes.first.graphics.single.svg,
      ),
      true,
    );
    final changed = project.copyWith(title: 'External change');
    final changedContents = changed.encode();
    await File(selectedPath!).writeAsString(changedContents);
    final changedResult = (await store.open(
      knownContents: contents,
      shareMediaFrom: project,
    ))!;
    expect(changedResult.project.title, 'External change');
    expect(changedResult.contents, changedContents);
    expect(identical(changedResult.contents, contents), false);
    await File(selectedPath!).writeAsString('{invalid JSON');
    await expectLater(
      store.open(knownContents: contents, shareMediaFrom: project),
      throwsFormatException,
    );
    expect(changedResult.contents, changedContents);
  });

  test('open binds native project but legacy import stays detached', () async {
    final project = DoodleProject(title: 'Arabic العربية');
    final store = ProjectStore();
    selectedPath = '${folder.path}/lesson.mbsketch';
    await File(selectedPath!).writeAsString(project.encode());
    final native = (await store.open())!;
    expect(native.project.id, project.id);
    expect(native.path, selectedPath);
    expect(native.contents, project.encode());
    selectedPath = '${folder.path}/legacy.obap';
    await File(selectedPath!).writeAsString(project.encode());
    final legacy = (await store.open())!;
    expect(legacy.project.id, project.id);
    expect(legacy.path, isNull);
    selectedPath = null;
    expect(await store.open(), isNull);
  });

  test(
    'save picker writes new file and cancellation reports no successful save',
    () async {
      final project = DoodleProject();
      final store = ProjectStore();
      expect((await store.save(project)).saved, false);
      selectedPath = '${folder.path}/new.mbsketch';
      final saved = await store.save(project);
      expect(saved.saved, true);
      expect(saved.path, selectedPath);
      expect(await File(selectedPath!).readAsString(), project.encode());
    },
  );

  test('two native opens retain their own save destinations across a delayed bookmark', () async {
    final store = _DelayedBookmarks();
    final a = DoodleProject(title: 'A'), b = DoodleProject(title: 'B');
    final pathA = '${folder.path}/A.mbsketch',
        pathB = '${folder.path}/B.mbsketch';
    await File(pathA).writeAsString(a.encode());
    await File(pathB).writeAsString(b.encode());
    selectedPath = pathA;
    final pending = store.open();
    await store.entered.future.timeout(const Duration(seconds: 4));
    selectedPath = pathB;
    final second = (await store.open())!;
    store.release.complete();
    final first = (await pending)!;
    expect(first.project.id, a.id);
    expect(first.path, pathA);
    expect(first.contents, a.encode());
    expect(second.project.id, b.id);
    expect(second.path, pathB);
    expect(second.contents, b.encode());
  });

  test(
    'discarded selection cannot replace the recent path for the same ID',
    () async {
      final store = ProjectStore();
      final current = DoodleProject(title: 'Current');
      final old = current.copyWith(title: 'Old');
      final original = '${folder.path}/current.mbsketch';
      await store.remember(current, path: original);
      selectedPath = '${folder.path}/old.mbsketch';
      await File(selectedPath!).writeAsString(old.encode());
      final candidate = await store.open(rememberOnOpen: false);
      expect(candidate!.path, selectedPath);
      expect((await store.recent()).single.title, current.title);
      expect(
        await store.prefs.getString('mbsketch.project.path.${current.id}'),
        original,
      );
    },
  );
}

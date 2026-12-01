import 'support/arb_catalog.dart';

import 'support/legacy_demo_project.dart';
import 'support/async_test_driver.dart';

import 'dart:async';
import 'dart:convert';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';

import 'preview_start_widget_test.dart' show DelayedPausePlatform;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'preview_start_widget_test.dart' show SilentAudioGlobal;

import 'package:mbsketch/features/library/data/built_in_templates.dart';

import 'library_sidebar_workflow_test.dart'
    show LibrarySidebarFixture, LibrarySidebarPreferences;

class TemplatePreparedAudio extends DelayedPausePlatform {
  @override
  Future<void> setSourceUrl(
    String id,
    String url, {
    bool? isLocal,
    String? mimeType,
  }) async {
    events[id]!.add(
      const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true),
    );
  }

  @override
  Future<void> setSourceBytes(
    String id,
    Uint8List bytes, {
    String? mimeType,
  }) async {
    events[id]!.add(
      const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true),
    );
  }
}

class TemplatePaths extends PathProviderPlatform {
  TemplatePaths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

// Widget hosts have no native plugins. Supply their transport only: the
// unchanged production waveform decoder still invokes actual host ffmpeg,
// writes/reads PCM, computes peaks and owns its temporary directory cleanup.
Future<void> installTemplateAudioHost() async {
  final previous = PathProviderPlatform.instance;
  final root = await Directory.systemTemp.createTemp('mbsketch-template-host-');
  PathProviderPlatform.instance = TemplatePaths(root.path);
  const ff = MethodChannel('flutter.arthenica.com/ffmpeg_kit');
  const events = MethodChannel('flutter.arthenica.com/ffmpeg_kit_event');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final sessions = <int, List<String>>{}, codes = <int, int>{};
  var next = 0;
  if (!const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(ff, (call) async {
      final args = call.arguments;
      debugPrint('TEMPLATE_QA host ${call.method}');
      switch (call.method) {
        case 'getLogLevel':
          return 16;
        case 'getPlatform':
          return 'qa-host';
        case 'getArch':
          return 'qa-host';
        case 'getPackageName':
          return 'full';
        case 'isLTSBuild':
          return false;
        case 'setLogLevel':
        case 'enableRedirection':
          return null;
        case 'ffmpegSession':
          final id = ++next;
          sessions[id] = (args['arguments'] as List).cast<String>();
          return {
            'sessionId': id,
            'createTime': DateTime.now().millisecondsSinceEpoch,
            'command': sessions[id]!.join(' '),
          };
        case 'ffmpegSessionExecute':
          final id = args['sessionId'] as int;
          final result = await Process.run(
            'ffmpeg',
            sessions[id]!,
          ).timeout(const Duration(seconds: 20));
          codes[id] = result.exitCode;
          return null;
        case 'abstractSessionGetReturnCode':
          return codes[args['sessionId']];
        default:
          throw PlatformException(
            code: 'QA unsupported FFmpegKit call',
            message: call.method,
          );
      }
    });
  }
  addTearDown(() async {
    messenger.setMockMethodCallHandler(ff, null);
    messenger.setMockMethodCallHandler(events, null);
    PathProviderPlatform.instance = previous;
    await root.delete(recursive: true);
  });
}

late String templateAudioBytes;
String realTemplateAudio() => templateAudioBytes;

class TemplateAssets {
  TemplateAssets(this.key);
  final String key;
  final requested = Completer<void>();
  final release = Completer<void>();
  bool fail = false;
  final seen = <String>[];
  void install() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (bytes) async {
          final name = const StringCodec().decodeMessage(bytes)!;
          seen.add(name);
          if (name == key) {
            if (!requested.isCompleted) requested.complete();
            await release.future;
            if (fail) return null;
          }
          final file = File(name);
          if (!await file.exists()) return null;
          final data = await file.readAsBytes();
          return ByteData.sublistView(data);
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
      rootBundle.clear();
    });
  }
}

Future<void> tapTemplate(LibrarySidebarFixture f, String name) async {
  await f.tab('Templates');
  final tile = find.widgetWithText(
    ListTile,
    expectedUiText(f.window.context as BuildContext, name),
  );
  await f.tester.scrollUntilVisible(
    tile,
    150,
    scrollable: find
        .ancestor(
          of: find.byIcon(Icons.dashboard).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await f.settle();
  expect(tile.hitTestable(), findsOneWidget);
  await f.tap(tile);
}

Future<LibrarySidebarFixture> openTemplateFixture(
  WidgetTester tester, {
  String locale = 'en',
}) async {
  rootBundle.clear();
  final previousPrefs = SharedPreferencesAsyncPlatform.instance;
  final previousAudio = AudioplayersPlatformInterface.instance;
  final previousGlobal = GlobalAudioplayersPlatformInterface.instance;
  final prefs = LibrarySidebarPreferences({'mbsketch.language': locale});
  SharedPreferencesAsyncPlatform.instance = prefs;
  AudioplayersPlatformInterface.instance = TemplatePreparedAudio();
  GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
  tester.view.physicalSize = const Size(1360, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    SharedPreferencesAsyncPlatform.instance = previousPrefs;
    AudioplayersPlatformInterface.instance = previousAudio;
    GlobalAudioplayersPlatformInterface.instance = previousGlobal;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    const MBSketchApp(demoProjectBuilder: legacyDemoProject, showDemo: true),
  );
  final f = LibrarySidebarFixture(
    tester,
    tester.state(find.byType(EditorWindow)),
    locale,
    prefs,
  );
  await f.until(() => f.window.ready as bool);
  debugPrint('TEMPLATE_QA actual editor ready');
  await f.settle();
  // Drain ordinary waveform loading/disposal before the widget test completes.
  // This does not replace the waveform decoder or weaken its error behavior.
  addTearDown(() async {
    await (() async {
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump().timeout(const Duration(seconds: 3));
      }
    })();
  });
  return f;
}

void main() {
  setUpAll(() async {
    await LibrarySidebarFixture.fonts();
    templateAudioBytes = base64Encode(
      await File('assets/sounds/writing_pencil.wav').readAsBytes(),
    );
    await installTemplateAudioHost();
  });
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'real template tile keeps scene content selection and one history step $locale',
      (tester) async {
        final f = await openTemplateFixture(tester, locale: locale);
        f.editor.load(
          DoodleProject(
            id: 'baseline',
            scenes: [Scene(id: 'original')],
          ),
        );
        await f.settle();
        final before = f.editor.state.project;
        await tapTemplate(f, 'Title Intro');
        await f.until(() => f.editor.state.project.scenes.length == 2);
        final added = f.editor.state.scene;
        expect(added.id, isNot('original'));
        expect(added.graphics, isNotEmpty);
        expect(f.editor.state.sceneIndex, 1);
        expect(f.editor.state.project.music, isNull);
        expect(f.editor.canUndo, isTrue);
        f.editor.undo();
        expect(f.editor.state.project, same(before));
        expect(f.editor.canUndo, isFalse);
        f.editor.redo();
        expect(f.editor.state.project.scenes.last.id, added.id);
      },
    );
  }
  testWidgets(
    'template music uses second undo step and legacy replacement policy',
    (tester) async {
      final f = await openTemplateFixture(tester);
      f.editor.load(
        DoodleProject(
          id: 'lesson',
          scenes: [Scene(id: 'initial')],
          music: AudioClip(
            name: 'writing_soft.wav',
            data: realTemplateAudio(),
            volume: .14,
            drawingOnly: true,
          ),
        ),
      );
      await f.settle();
      final before = f.editor.state.project;
      await tapTemplate(f, BuiltInTemplates.dartAsyncGenerators);
      await f.until(
        () => f.editor.state.project.music?.name == 'writing_pencil.wav',
      );
      final applied = f.editor.state.project;
      expect(applied.scenes.length, 2);
      expect(
        applied.scenes.last.voiceover?.name,
        'dart-async-generators-narration.m4a',
      );
      expect(applied.music!.volume, .22);
      expect(applied.music!.drawingOnly, isTrue);
      f.editor.undo();
      expect(f.editor.state.project.scenes.length, 2);
      expect(f.editor.state.project.music, same(before.music));
      f.editor.undo();
      expect(f.editor.state.project, same(before));
      expect(f.editor.canUndo, isFalse);
      f.editor.redo();
      f.editor.redo();
      expect(f.editor.state.project, same(applied));
    },
  );
  testWidgets(
    'existing user music survives lesson and has only scene history',
    (tester) async {
      final f = await openTemplateFixture(tester);
      final music = AudioClip(name: 'owner.wav', data: realTemplateAudio());
      f.editor.load(
        DoodleProject(
          scenes: [Scene(id: 'first')],
          music: music,
        ),
      );
      await f.settle();
      final before = f.editor.state.project;
      await tapTemplate(f, BuiltInTemplates.dartAsyncGenerators);
      await f.until(() => f.editor.state.project.scenes.length == 2);
      await f.settle();
      expect(f.editor.state.project.music, same(music));
      f.editor.undo();
      expect(f.editor.state.project, same(before));
      expect(f.editor.canUndo, isFalse);
    },
  );
  testWidgets(
    'first load applies to latest project scene and preserves unrelated edits',
    (tester) async {
      final f = await openTemplateFixture(tester);
      final gate = TemplateAssets('assets/library/peep-102.svg')..install();
      await tapTemplate(f, 'Title Intro');
      await f.until(() => gate.requested.isCompleted);
      final next = DoodleProject(
        id: 'new-project',
        title: 'legitimate edit',
        scenes: [
          Scene(id: 'a'),
          Scene(id: 'b'),
        ],
      );
      f.editor.load(next);
      f.editor.selectScene(1);
      await f.settle();
      gate.release.complete();
      await f.until(() => f.editor.state.project.scenes.length == 3);
      expect(f.editor.state.project.id, 'new-project');
      expect(f.editor.state.project.title, 'legitimate edit');
      expect(f.editor.state.project.scenes.take(2), next.scenes);
      expect(f.editor.state.sceneIndex, 2);
      f.editor.undo();
      expect(f.editor.state.project, same(next));
    },
  );
  testWidgets(
    'suggested music awaited before insertion uses latest project music',
    (tester) async {
      final f = await openTemplateFixture(tester);
      f.editor.load(DoodleProject(scenes: [Scene(id: 'old')]));
      await f.settle();
      final gate = TemplateAssets('assets/sounds/writing_pencil.wav')
        ..install();
      await tapTemplate(f, BuiltInTemplates.dartAsyncGenerators);
      await f.until(() => gate.requested.isCompleted);
      expect(f.editor.state.project.scenes.length, 1);
      final music = AudioClip(
        name: 'owner-late.wav',
        data: realTemplateAudio(),
      );
      final next = DoodleProject(
        id: 'new',
        scenes: [Scene(id: 'new')],
        music: music,
      );
      f.editor.load(next);
      await f.settle();
      gate.release.complete();
      await f.until(() => f.editor.state.project.scenes.length == 2);
      await f.settle();
      expect(f.editor.state.project.id, 'new');
      expect(f.editor.state.project.music, same(music));
      f.editor.undo();
      expect(f.editor.state.project, same(next));
      expect(f.editor.canUndo, isFalse);
    },
  );
  testWidgets('asset failure keeps project and retry from real tile works', (
    tester,
  ) async {
    final f = await openTemplateFixture(tester);
    final before = f.editor.state.project;
    final gate = TemplateAssets('assets/library/peep-102.svg')..install();
    gate.fail = true;
    await tapTemplate(f, 'Title Intro');
    await f.until(() => gate.requested.isCompleted);
    gate.release.complete();
    await f.settle();
    expect(f.editor.state.project, same(before));
    expect(find.textContaining('Unable to load asset'), findsWidgets);
    gate.fail = false;
    rootBundle.clear();
    await tapTemplate(f, 'Title Intro');
    await f.until(
      () => f.editor.state.project.scenes.length == before.scenes.length + 1,
    );
  });
  testWidgets(
    'closing editor during load leaves original handler failure rather than new guard',
    (tester) async {
      final f = await openTemplateFixture(tester);
      final gate = TemplateAssets('assets/library/peep-102.svg')..install();
      Object? error;
      var done = false;
      final pending = (f.window.addTemplate('Title Intro') as Future<void>)
          .then<void>(
            (_) {
              done = true;
            },
            onError: (Object e) {
              error = e;
              done = true;
            },
          );
      await f.until(() => gate.requested.isCompleted);
      await tester.pumpWidget(const SizedBox());
      gate.release.complete();
      await f.until(() => done);
      await pumpPendingOperation(tester, pending);
      expect(error, isStateError);
      expect(f.editor.isClosed, isTrue);
    },
  );
}

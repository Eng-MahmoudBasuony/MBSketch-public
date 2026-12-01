import 'support/arb_catalog.dart';

import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter/material.dart';

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/scene_audio_dialog.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_settings_content.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

class Editor extends EditorCubit {
  Editor(super.artworks, {super.project});
  @override
  Future<void> rebuild() async {}
}

final class AudioFile extends DarwinPlatformFile {
  AudioFile(String name) : super(name: name, uri: Uri.file('/qa/$name'));
  @override
  Future<int> length() async => 3;
  @override
  Future<Uint8List> readAsBytes() async => Uint8List.fromList([1, 2, 3]);
}

class AudioPicker extends FilePickerMemory {
  AudioPicker(this.files);
  final List<PlatformFile> files;
  int calls = 0;
  @override
  Future<List<PlatformFile>> pickFiles(
    PickerLocation location, {
    required List<String> extensions,
  }) async {
    calls++;
    return files;
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  for (final count in [1, 3]) {
    testWidgets(
      'first import accepts $count recordings in the same reviewed draft',
      (tester) async {
        final editor = Editor(
          ArtworkStore(),
          project: DoodleProject(scenes: [Scene(holdDuration: 10)]),
        );
        addTearDown(editor.close);
        final original = editor.state.scene;
        final picker = AudioPicker([
          for (var i = 0; i < count; i++) AudioFile('first$i.wav'),
        ]);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  child: const Text('open'),
                  onPressed: () => showSceneAudioDialog(
                    context,
                    editor: editor,
                    waveforms: WaveformRepository(
                      decode: (_) async => Waveform([.1], 1),
                    ),
                    picker: picker,
                    sceneDuration: 10,
                    pickWhenEmpty: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await (() async {
          await tester.pump();
          for (
            var i = 0;
            i < 100 && find.text('first${count - 1}.wav').evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
        })();
        await tester.pumpAndSettle();
        expect(picker.calls, 1);
        for (var i = 0; i < count; i++) {
          expect(find.text('first$i.wav'), findsWidgets);
        }
        expect(editor.state.scene, same(original));
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(editor.state.scene.audioClips.length, count);
        expect(editor.state.scene.audioClips.first.clip.name, 'first0.wav');
        editor.undo();
        expect(editor.state.scene, same(original));
        editor.redo();
        expect(editor.state.scene.audioClips.length, count);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1360, 850), const Size(520, 600)]) {
      testWidgets(
        'three recordings keep validation and hold visible $language $size',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source = Scene(
            audioClips: [
              for (var i = 0; i < 3; i++)
                SceneAudioClip(
                  id: 'c$i',
                  clip: AudioClip(name: 'part$i.wav', data: 'AQID'),
                  start: i * 60,
                  sourceDuration: 60,
                ),
            ],
          );
          final editor = Editor(
            ArtworkStore(),
            project: DoodleProject(scenes: [source]),
          );
          addTearDown(editor.close);
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSceneAudioDialog(
                      context,
                      editor: editor,
                      waveforms: WaveformRepository(),
                      picker: FilePickerMemory(),
                      sceneDuration: 40,
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          String tr(String text) =>
              language == 'ar' ? arbArabicStrings[text]! : text;
          final warning = find.text(
            tr(
              'Audio exceeds the scene. Extend the scene hold or adjust timing.',
            ),
          );
          expect(warning.hitTestable(), findsOneWidget);
          expect(find.byType(Checkbox).hitTestable(), findsOneWidget);
          expect(find.text(tr('Apply')).hitTestable(), findsOneWidget);
          await tester.tap(find.text(tr('Apply')));
          await tester.pumpAndSettle();
          expect(editor.state.scene, same(source));
          await tester.ensureVisible(find.byType(AudioSettingsContent));
          await tester.pumpAndSettle();
          // Edit while focused, then switch sources: the next clip owns its fields.
          final start = find.descendant(
            of: find.byType(NumericField).first,
            matching: find.byType(TextField),
          );
          await tester.enterText(start, '5');
          await tester.ensureVisible(find.text('part1.wav').first);
          await tester.tap(find.text('part1.wav').first);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<AudioSettingsContent>(find.byType(AudioSettingsContent))
                .name,
            'part1.wav',
          );
          final fields = tester
              .widgetList<TextField>(find.byType(TextField))
              .toList();
          expect(fields.first.controller!.text, '0');
          await tester.ensureVisible(find.text(tr('Remove audio')));
          await tester.tap(find.text(tr('Remove audio')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<AudioSettingsContent>(find.byType(AudioSettingsContent))
                .name,
            'part2.wav',
          );
          // The fixed footer remains reachable after scrolling and selection changes.
          expect(find.byType(Checkbox).hitTestable(), findsOneWidget);
          await tester.tap(find.byType(Checkbox));
          await tester.pumpAndSettle();
          expect(warning, findsNothing);
          await tester.tap(find.text(tr('Apply')));
          await tester.pumpAndSettle();
          expect(editor.state.scene.audioClips.map((c) => c.id), ['c0', 'c2']);
          expect(editor.state.scene.audioClips.first.clip.trimStart, 5);
          expect(editor.state.scene.holdDuration, 75);
          editor.undo();
          expect(editor.state.scene, same(source));
          editor.redo();
          expect(editor.state.scene.audioClips.length, 2);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  for (final language in ['en', 'ar']) {
    for (final width in [520.0, 1100.0]) {
      testWidgets(
        'scene audio draft, RTL/LTR and cancellation $language $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final source = Scene(
            audioClips: [
              for (var i = 0; i < 2; i++)
                SceneAudioClip(
                  id: 'c$i',
                  clip: AudioClip(name: 'part$i.wav', data: 'AQID'),
                  start: i * 2,
                  sourceDuration: 2,
                ),
            ],
          );
          final editor = Editor(
            ArtworkStore(),
            project: DoodleProject(scenes: [source]),
          );
          addTearDown(editor.close);
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSceneAudioDialog(
                      context,
                      editor: editor,
                      waveforms: WaveformRepository(),
                      picker: FilePickerMemory(),
                      sceneDuration: 4,
                      initialClipId: 'c1',
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(find.text('part0.wav'), findsWidgets);
          expect(find.text('part1.wav'), findsWidgets);
          expect(
            tester
                .widget<AudioSettingsContent>(find.byType(AudioSettingsContent))
                .name,
            'part1.wav',
          );
          expect(tester.takeException(), isNull);
          await tester.tap(find.byType(Switch));
          await tester.pumpAndSettle();
          expect(editor.state.scene, same(source));
          await tester.tap(
            find.text(
              language == 'ar' ? arbArabicStrings['Cancel']! : 'Cancel',
            ),
          );
          await tester.pumpAndSettle();
          expect(editor.state.scene, same(source));
        },
      );
    }
  }
}

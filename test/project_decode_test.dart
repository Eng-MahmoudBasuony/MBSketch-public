import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/project_json_decode.dart';
import 'package:mbsketch/features/project_files/data/project_decode.dart';
import 'package:mbsketch/features/project_files/data/project_importer.dart';

int currentIsolate(String _) => Isolate.current.hashCode;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('repeated embedded media share immutable decoded values without changing project serialization or extensions', () {
    final payload = 'embedded-media-' * (projectSharedStringMinimumLength ~/ 4);
    final original = DoodleProject(
      title: 'العربية / English',
      sourceJson: {
        'FutureData': [
          payload,
          {'other': payload},
        ],
        'Pinned': true,
      },
      scenes: [
        for (var i = 0; i < 3; i++)
          Scene(
            id: 'scene-$i',
            voiceover: AudioClip(
              name: 'Original',
              data: payload,
              trimStart: .2,
              trimEnd: 1.8,
              volume: .7,
            ),
            graphics: [
              Graphic(id: 'graphic-$i', svg: payload, delay: .3, duration: 2),
            ],
          ),
      ],
    );
    final encoded = original.encode();
    final decoded = DoodleProject.decode(encoded);
    expect(decoded.encode(), encoded);
    expect(
      identical(
        decoded.scenes.first.graphics.single.svg,
        decoded.scenes.last.graphics.single.svg,
      ),
      true,
    );
    expect(
      identical(
        decoded.scenes.first.voiceover!.data,
        decoded.scenes.last.voiceover!.data,
      ),
      true,
    );
    expect(
      identical(
        decoded.scenes.first.voiceover!.data,
        decoded.sourceJson['FutureData'][0],
      ),
      true,
    );
    expect(
      () => (decoded.sourceJson['FutureData'] as List).clear(),
      throwsUnsupportedError,
    );
    final again = decodeProjectJson(
      jsonEncode([original.toJson(), original.toJson()]),
    ) as List;
    expect(again, [original.toJson(), original.toJson()]);
    final a = DoodleProject.fromJson(Map<String, dynamic>.from(again.first));
    final b = DoodleProject.fromJson(Map<String, dynamic>.from(again.last));
    expect(
      identical(a.scenes.first.voiceover!.data, b.scenes.first.voiceover!.data),
      true,
    );
    expect(() => decodeProjectJson('{not JSON'), throwsFormatException);
  });

  test('import borrows matching immutable media but reads changed values and linked assets afresh', () async {
    final media = 'same-embedded-media-' * 5000;
    final old = DoodleProject(
      scenes: [
        Scene(graphics: [Graphic(svg: media)]),
      ],
    );
    final text = old.encode();
    final imported = await importProject(
      text,
      (_) async => null,
      shareMediaFrom: old,
    );
    expect(imported.project.encode(), text);
    expect(
      identical(
        imported.project.scenes.first.graphics.single.svg,
        old.scenes.first.graphics.single.svg,
      ),
      true,
    );
    expect(identical(imported.project.sourceJson, old.sourceJson), false);
    final changed = old.copyWith(
      title: 'تغيير / external',
      scenes: [
        Scene(
          sourceJson: const {'VoiceoverPath': 'voice.wav'},
          graphics: [Graphic(svg: '$media changed')],
        ),
      ],
    );
    final reads = <String>[];
    final fresh = await importProject(changed.encode(), (path) async {
      reads.add(path);
      return Uint8List.fromList([7, 8, 9]);
    }, shareMediaFrom: old);
    expect(fresh.project.title, changed.title);
    expect(fresh.project.scenes.first.graphics.single.svg, '$media changed');
    expect(reads, ['voice.wav']);
    expect(fresh.project.scenes.first.voiceover!.data, base64Encode([7, 8, 9]));
  });

  test(
    'small decoding stays inline; large native decoding uses another isolate',
    () async {
      final mainIsolate = Isolate.current.hashCode;
      expect(
        await decodeProjectInput('small', currentIsolate, debugLabel: 'small'),
        mainIsolate,
      );
      final large = await decodeProjectInput(
        'x' * (projectDecodeInlineLimit + 1),
        currentIsolate,
        debugLabel: 'large',
      );
      expect(large, kIsWeb ? mainIsolate : isNot(mainIsolate));
    },
  );

  test('large import preserves source, manual timing and audio backups while hydrating legacy links', () async {
    const original = AudioClip(
      name: 'original',
      data: 'original-bytes',
      volume: .7,
    );
    final voice = AudioClip(
      name: 'leveled',
      data: 'prepared-bytes',
      beforeLeveling: original,
      trimStart: .2,
      trimEnd: 1.8,
      volume: .9,
    );
    final project = DoodleProject(
      title: 'Arabic العربية / English',
      music: const AudioClip(name: 'music', data: 'music-bytes'),
      scenes: [
        Scene(
          voiceover: voice,
          graphics: [Graphic(text: 'hosted', delay: .4, duration: 1.7)],
        ),
        Scene(
          sourceJson: const {
            'VoiceoverPath': 'voice.wav',
            'VoiceoverTrimStart': .1,
            'VoiceoverTrimEnd': .8,
          },
        ),
      ],
    );
    final source = project.toJson()
      ..['OpaqueSource'] = 'x' * (projectDecodeInlineLimit + 1)
      ..['ManualSync'] = {'pinned': true};
    final settings = source['Settings'] as Map<String, dynamic>;
    settings['CustomHandImagePath'] = 'missing-hand.png';
    final reads = <String>[];
    final result = await importProject(jsonEncode(source), (path) async {
      reads.add(path);
      return path == 'voice.wav' ? Uint8List.fromList([1, 2, 3]) : null;
    });
    expect(result.project.id, project.id);
    expect(result.project.title, project.title);
    expect(result.project.sourceJson['OpaqueSource'], source['OpaqueSource']);
    expect(result.project.sourceJson['ManualSync'], source['ManualSync']);
    expect(result.project.music!.toJson(), project.music!.toJson());
    expect(result.project.scenes.first.voiceover!.toJson(), voice.toJson());
    expect(
      result.project.scenes.first.graphics.single.toJson(),
      project.scenes.first.graphics.single.toJson(),
    );
    expect(result.project.scenes.last.voiceover!.data, base64Encode([1, 2, 3]));
    expect(result.project.scenes.last.voiceover!.trimStart, .1);
    expect(reads, ['voice.wav', 'missing-hand.png']);
    expect(result.warnings.single, contains('missing-hand.png'));
  });

  test(
    'large invalid input retains format errors before any linked asset access',
    () async {
      var reads = 0;
      await expectLater(
        importProject('x' * (projectDecodeInlineLimit + 1), (_) async {
          reads++;
          return null;
        }),
        throwsFormatException,
      );
      expect(reads, 0);
    },
  );

  test(
    'background import retains connected artwork and arrow bounds exactly',
    () async {
      for (final delta in [
        (160.125, 90.375),
        (-180.25, 40.125),
        (50.25, -160.125),
      ]) {
        final source = DoodleProject(
          scenes: [
            Scene(
              graphics: [
                Graphic(id: 'from', text: 'العربية', rotation: .23),
                Graphic(id: 'to', text: 'English', x: delta.$1, y: delta.$2),
                Graphic(
                  id: 'connection',
                  sourceJson: const {
                    'FlutterConnection': {
                      'from': 'from',
                      'to': 'to',
                      'arrow': true,
                    },
                  },
                ),
              ],
            ),
          ],
        );
        final json = source.toJson()
          ..['PreservedMetadata'] = 'x' * (projectDecodeInlineLimit + 1);
        final result = await importProject(jsonEncode(json), (_) async => null);
        expect(result.warnings, isEmpty);
        expect(result.project.toJson(), json);
        final connector = result.project.scenes.single.graphics.last;
        final pathData = RegExp(r'<path d="([^"]+)"')
            .firstMatch(connector.svg!)![1]!;
        expect(
          connector.rect,
          parseSvgPathData(pathData).getBounds().inflate(1.25),
        );
      }
    },
  );
}

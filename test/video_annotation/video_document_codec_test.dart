import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/domain/project.dart' show AudioClip;
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_store.dart';

import 'video_document_test.dart' as fixture;

void main() {
  final codec = VideoDocumentCodec();
  VideoDocumentFile example() {
    final manual = fixture.sample(41000, manual: true);
    return VideoDocumentFile(
      fixture.document().copyWith(
        targets: [
          fixture.target(
            path: TrackingPath(
              identity: fixture.targetIdentity,
              samples: [
                fixture.sample(0),
                manual,
                TrackingSample(
                  presentationTime: fixture.us(75000),
                  status: TrackingStatus.cut,
                ),
              ],
            ),
          ),
        ],
        audio: [
          VideoAudioPlacement(
            id: 'audio',
            clip: const AudioClip(
              name: 'تعليق',
              data: 'approved-data',
              trimStart: .01,
              trimEnd: .09,
              volume: .5,
              beforeLeveling: AudioClip(
                name: 'original',
                data: 'original-data',
              ),
            ),
            start: fixture.us(0),
            sourceDuration: fixture.us(100000),
          ),
        ],
      ),
    );
  }

  test('rational media PTS round trip retains native seek precision', () {
    final video = VideoSource(
      path: '/source.mp4',
      fingerprint: 'source',
      width: 100,
      height: 100,
      duration: fixture.us(100000),
      frameTimes: [fixture.us(0), fixture.us(33333), fixture.us(66667)],
      frameTicks: [
        SourceFrameTime(0, 30),
        SourceFrameTime(1, 30),
        SourceFrameTime(2, 30),
      ],
    );
    final file = VideoDocumentFile(
      VideoAnnotationDocument(id: 'doc', title: 'video', source: video),
    );
    final reopened = codec.decode(codec.encode(file));
    expect(reopened.document.source.frameTicks, video.frameTicks);
    expect(reopened.document.source.frameTicks[1].timescale, 30);
  });
  test(
    'versioned round trip retains IDs, artwork, timing, audio and corrections',
    () {
      final original = example();
      final decoded = codec.decode(codec.encode(original));
      expect(codec.toJson(decoded), codec.toJson(original));
      expect(decoded.document.annotations.single.graphic.text, 'Hosted مستضاف');
      expect(
        decoded.document.targets.single.path!.samples[1].origin,
        TrackingSampleOrigin.manual,
      );
      expect(
        decoded.document.targets.single.path!.samples.last.transform,
        isNull,
      );
      expect(
        decoded.document.audio.single.clip.beforeLeveling!.data,
        'original-data',
      );
      expect(decoded.document.annotations.single.timing.hold, isNull);
    },
  );
  test(
    'extension fields survive edits and removed entities are not resurrected',
    () {
      final json = codec.toJson(example());
      json['future'] = {
        'nested': [1, 2],
      };
      (json['source'] as Map)['future'] = 'source';
      ((json['annotations'] as List).single as Map)['future'] = 'annotation';
      (((json['annotations'] as List).single as Map)['timing']
              as Map)['future'] =
          'timing';
      final loaded = codec.fromJson(json);
      (json['future'] as Map)['nested'] = <int>[];
      final saved = codec.toJson(
        loaded.withDocument(loaded.document.copyWith(title: 'new title')),
      );
      expect(saved['future'], {
        'nested': [1, 2],
      });
      expect((saved['source'] as Map)['future'], 'source');
      expect(
        ((saved['annotations'] as List).single as Map)['future'],
        'annotation',
      );
      expect(
        (((saved['annotations'] as List).single as Map)['timing']
            as Map)['future'],
        'timing',
      );
      expect(
        codec.toJson(
          loaded.withDocument(loaded.document.copyWith(annotations: [])),
        )['annotations'],
        isEmpty,
      );
    },
  );
  test('unsupported versions, malformed geometry and invalid wire types fail closed', () {
    for (final mutate in <void Function(Map<String, dynamic>)>[
      (j) => j['version'] = 2,
      (j) => j['format'] = 'drawing',
      (j) => (j['source'] as Map)['durationUs'] = 1.5,
      (j) => ((j['targets'] as List).single as Map)['region'] = [0, 0, 2, 2],
      (j) => ((j['targets'] as List).single as Map)['samples'] = [
        {
          'timeUs': 0,
          'status': 'lost',
          'origin': 'analysis',
          'transform': [1, 0, 0, 0, 1, 0],
        },
      ],
      (j) => (((j['audio'] as List).single as Map)['clip'] as Map)['volume'] =
          'loud',
      (j) => ((j['annotations'] as List).single as Map)['id'] = 'another',
    ]) {
      final j = jsonDecode(codec.encode(example())) as Map<String, dynamic>;
      mutate(j);
      expect(
        () => codec.fromJson(j),
        throwsA(anyOf(isA<FormatException>(), isA<ArgumentError>())),
      );
    }
  });
  test(
    'actual file save/reopen is independent and rejects external changes',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'video-document-contract-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final path = '${directory.path}/شرح.mbs-video';
      final store = VideoDocumentStore();
      final file = example();
      final firstDigest = await store.save(path, file);
      final opened = await store.read(path);
      expect(opened.contentFingerprint, firstDigest);
      expect(codec.toJson(opened.file), codec.toJson(file));
      final changed = opened.file.withDocument(
        opened.file.document.copyWith(title: 'edited'),
      );
      final secondDigest = await store.save(
        path,
        changed,
        expectedFingerprint: firstDigest,
      );
      expect(secondDigest, isNot(firstDigest));
      await File(path).writeAsString('external edit');
      await expectLater(
        store.save(path, changed, expectedFingerprint: secondDigest),
        throwsStateError,
      );
      await expectLater(store.save(path, file), throwsStateError);
      expect(await File(path).readAsString(), 'external edit');
      expect(await directory.list().length, 1);
    },
  );
}

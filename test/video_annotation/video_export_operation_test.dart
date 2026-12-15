import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/export/use_cases/video_export_operation.dart';
import 'package:mbsketch/features/video_annotation/domain/export/video_export_schedule.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_inspector.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/video_mp4_encoder.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';

import 'video_export_frames_test.dart' as fixture;
import 'video_import_test.dart' as inspection_fixture;

class Inspector implements VideoInspector {
  Inspector(this.source, {this.changeAfterEncoding = false});
  final VideoSource source;
  final bool changeAfterEncoding;
  int inspections = 0;
  @override
  VideoInspection inspect(String path) {
    inspections++;
    final job = inspection_fixture.Inspection();
    job.completion.complete(
      changeAfterEncoding && inspections > 1
          ? VideoSource(
              path: source.path,
              fingerprint: 'changed',
              width: source.width,
              height: source.height,
              duration: source.duration,
              frameTimes: source.frameTimes,
              frameTicks: source.frameTicks,
            )
          : source,
    );
    return job;
  }
}

class Audio implements PreparedVideoAudio {
  Audio({this.failClose = false});
  final bool failClose;
  int closes = 0;
  @override
  String get path => '/owned/prepared.wav';
  @override
  Future<void> close() async {
    closes++;
    if (failClose) throw StateError('PCM cleanup failed');
  }
}

class Preparation implements VideoAudioMixPreparation {
  Preparation(this.audio);
  final Audio audio;
  @override
  Future<PreparedVideoAudio> get result async => audio;
  @override
  void cancel() {}
}

class Mixer implements VideoAudioMixer {
  Mixer(this.audio);
  final Audio audio;
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) => Preparation(audio);
}

class Video implements EncodedVideo {
  int closes = 0;
  @override
  String get path => '/owned/video.mp4';
  @override
  Future<void> close() async {
    closes++;
  }
}

class Encoder implements VideoMp4Encoder {
  final output = Video();
  String? audio;
  @override
  Future<EncodedVideo> encode({
    required VideoExportSchedule schedule,
    required Stream<Uint8List> frames,
    required ExportCancellation cancellation,
    String? preparedAudioPath,
    int audioChannels = 2,
  }) async {
    audio = preparedAudioPath;
    return output;
  }
}

VideoAnnotationDocument document() {
  final source = fixture.document();
  return source.copyWith(
    audio: [
      VideoAudioPlacement(
        id: 'voice',
        clip: AudioClip(name: 'voice', data: 'AQ==', trimEnd: .05),
        start: Duration.zero,
        sourceDuration: const Duration(seconds: 1),
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('source validation brackets encoding; only successful media transfers ownership', () async {
    final source = document(), encoder = Encoder(), audio = Audio();
    final inspector = Inspector(source.source);
    final operation = VideoExportOperation(
      document: source,
      inspector: inspector,
      decoder: fixture.Frames(),
      mixer: Mixer(audio),
      encoder: encoder,
    );
    final result = await operation.result;
    expect(result, same(encoder.output));
    expect(inspector.inspections, 2);
    expect(encoder.audio, audio.path);
    expect(audio.closes, 1);
    expect(encoder.output.closes, 0);
    await result.close();
    expect(encoder.output.closes, 1);
  });
  test(
    'changed source or preparation teardown failure releases unpublished video',
    () async {
      for (final change in [true, false]) {
        final source = document(),
            encoder = Encoder(),
            audio = Audio(failClose: !change);
        final operation = VideoExportOperation(
          document: source,
          inspector: Inspector(source.source, changeAfterEncoding: change),
          decoder: fixture.Frames(),
          mixer: Mixer(audio),
          encoder: encoder,
        );
        await expectLater(operation.result, throwsStateError);
        expect(encoder.output.closes, 1);
        expect(audio.closes, greaterThanOrEqualTo(1));
      }
    },
  );
}

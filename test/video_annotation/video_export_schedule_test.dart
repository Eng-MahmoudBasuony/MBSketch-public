import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/video_format.dart';
import 'package:mbsketch/features/video_annotation/domain/export/video_export_schedule.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';

import 'video_document_test.dart' as fixture;

void main() {
  test('rounded microseconds never select a source frame in the future', () {
    final source = VideoSource(
      path: '/video',
      fingerprint: 'fraction',
      width: 100,
      height: 100,
      duration: fixture.us(80000),
      frameTimes: [Duration.zero, fixture.us(41667)],
      frameTicks: [
        SourceFrameTime(0, 10000000),
        SourceFrameTime(416668, 10000000),
      ],
    );
    final schedule = VideoExportSchedule(source, VideoRate.film);
    expect(schedule.sample(1).clockTime, fixture.us(41667));
    expect(schedule.sample(1).sourceFrame, source.frameTicks.first);
  });
  test('CFR export holds exact VFR source PTS without scene tail or average source FPS', () {
    final source = fixture.source();
    final schedule = VideoExportSchedule(source, VideoRate.standard);
    expect(schedule.frameCount, 3);
    expect(schedule.sample(0).sourceFrame, source.frameTicks[0]);
    expect(schedule.sample(1).sourceFrame, source.frameTicks[1]);
    expect(schedule.sample(2).sourceFrame, source.frameTicks[2]);
    expect(schedule.sample(1).outputTime, SourceFrameTime(1, 30));
    expect(() => schedule.sample(-1), throwsRangeError);
    expect(() => schedule.sample(3), throwsRangeError);
  });
  test('NTSC clock stays rational and last sampled ink clock stays before the source end', () {
    final source = VideoSource(
      path: '/video',
      fingerprint: 'fixture',
      width: 100,
      height: 100,
      duration: fixture.us(33367),
      frameTimes: [Duration.zero],
    );
    final schedule = VideoExportSchedule(source, VideoRate.ntsc30);
    expect(schedule.frameCount, 2);
    final last = schedule.sample(1);
    expect(last.outputTime, SourceFrameTime(1001, 30000));
    expect(last.clockTime, fixture.us(33366));
    expect(last.sourceFrame, source.frameTicks.first);
    for (final rate in VideoRate.values) {
      final longSource = VideoSource(
        path: '/video',
        fingerprint: 'long',
        width: 1920,
        height: 1080,
        duration: const Duration(hours: 1),
        frameTimes: [Duration.zero],
      );
      final long = VideoExportSchedule(longSource, rate);
      expect(
        long.sample(long.frameCount - 1).clockTime < longSource.duration,
        isTrue,
      );
      expect(
        long.sample(long.frameCount - 1).outputTime.value,
        (long.frameCount - 1) * rate.denominator,
      );
    }
  });
}

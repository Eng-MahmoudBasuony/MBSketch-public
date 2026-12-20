import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';

import '../../../../../core/rendering/audio_timeline.dart';
import '../../../../../core/rendering/export_timeline.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';

part 'media_decode.dart';
part 'picture_checks.dart';
part 'speech_checks.dart';

/// Only the current job's committed video is accepted by the caller. A
/// failed verification must never discard a successfully exported artifact.
Future<Map<String, Object>> verifyExport(
  ProjectPlan plan,
  String video,
  DoodleRenderer renderer,
  bool Function() current,
) async {
  final report = _Report(plan);
  Directory? scratch;
  try {
    if (!current()) throw const _Stale();
    final file = File(video);
    if (!await file.exists() || await file.length() == 0) {
      report.warn('missingVideo');
      return report.json();
    }
    scratch = await Directory.systemTemp.createTemp('mbs-check-');
    final media = _Decode(scratch, file.absolute.path);
    final regions = resolveAudioRegions(plan, forExport: true);
    await media.read(report, regions, current);
    if (!current()) throw const _Stale();
    if (media.hasVideo) {
      await report.pictures(media.frames, renderer, current);
      if (media.hasAudio && regions.isNotEmpty) {
        await report.speech(media, regions, current);
      }
    }
  } on _Stale {
    report.incomplete = 'stale';
  } on _InvalidMedia {
    report.warn('decodeFailed');
  } catch (_) {
    report.incomplete = 'verificationUnavailable';
  } finally {
    try {
      await scratch?.delete(recursive: true);
    } on FileSystemException {
      report.incomplete = 'cleanupFailed';
    }
  }
  return report.json();
}

final class _Stale implements Exception {
  const _Stale();
}

final class _InvalidMedia implements Exception {
  const _InvalidMedia();
}

final class _Report {
  _Report(this.plan);
  final ProjectPlan plan;
  double get fps => plan.project.settings.videoRate.fps;
  int get expected => exportFrameCount(plan);
  int decoded = 0, compared = 0, checked = 0;
  double? duration;
  final issues = <Map<String, Object>>[];
  String? incomplete;

  void checkStarts(Object? audio, Object? video) {
    // Raw streams lose timestamps. Check the container before decoding.
    final sound = double.tryParse('$audio');
    final picture = double.tryParse('$video');
    if (sound == null ||
        picture == null ||
        !sound.isFinite ||
        !picture.isFinite) {
      incomplete = 'startTimeUnavailable';
    } else if (math.max(sound.abs(), (sound - picture).abs()) > 1 / fps) {
      warn('audioStartMismatch');
    }
  }

  void warn(String code, {double? seconds, int? scene}) {
    if (issues.length < 48) {
      issues.add({'code': code, 'seconds': ?seconds, 'scene': ?scene});
    }
  }

  Map<String, Object> json() => {
    'status': incomplete != null
        ? 'partial'
        : issues.isEmpty
        ? 'clear'
        : 'warnings',
    'reason': ?incomplete,
    'issues': issues,
    'decodedFrames': decoded,
    'expectedFrames': expected,
    'comparedFrames': compared,
    'checkedClips': checked,
    'duration': ?duration,
  };
}

import 'dart:convert';

import '../../../core/document/domain/element_exit.dart';
import '../../../core/document/domain/graphic.dart';
import '../../../core/document/domain/project.dart' show AudioClip, ProjectSettings;
import '../domain/video_document_file.dart';
export '../domain/video_document_file.dart';
import '../domain/annotation_timing.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_path.dart';
import '../domain/tracking_region.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_source.dart';
import '../domain/video_tracking_target.dart';

class VideoDocumentCodec {
  static const format = 'mbsketch.video-annotation';
  static const version = 1;

  String encode(VideoDocumentFile file) => jsonEncode(toJson(file));
  VideoDocumentFile decode(String text) => fromJson(jsonDecode(text));

  Map<String, dynamic> toJson(VideoDocumentFile file) {
    final document = file.document;
    final previousAnnotations = _index(file.original['annotations']);
    final previousTargets = _index(file.original['targets']);
    final previousAudio = _index(file.original['audio']);
    return {
      ...file.original,
      'format': format,
      'version': version,
      'id': document.id,
      'title': document.title,
      'source': _extend(file.original['source'], {
        'path': document.source.path,
        'fingerprint': document.source.fingerprint,
        'width': document.source.width,
        'height': document.source.height,
        'durationUs': document.source.duration.inMicroseconds,
        'originUs': document.source.firstPresentationTime.inMicroseconds,
        'hasAudio': document.source.hasAudio,
        'frameTicks': document.source.frameTicks
            .map((t) => [t.value, t.timescale])
            .toList(),
        'frameTimesUs': document.source.frameTimes
            .map((t) => t.inMicroseconds)
            .toList(),
      }),
      'settings': _extend(
        file.original['settings'],
        document.drawingSettings.toJson(),
      ),
      'originalAudioVolume': document.originalAudioVolume,
      'annotations': [
        for (final annotation in document.annotations)
          _extend(previousAnnotations[annotation.id], {
            'id': annotation.id,
            'graphic': annotation.graphic.toJson(),
            'targetId': annotation.targetId,
            'timing': {
              'startUs': annotation.timing.start.inMicroseconds,
              'drawUs': annotation.timing.drawDuration.inMicroseconds,
              'holdUs': annotation.timing.hold?.inMicroseconds,
              'exitUs': annotation.timing.exitDuration.inMicroseconds,
            },
            'exitMotion': annotation.exitMotion.name,
            'exitDirection': annotation.exitDirection.name,
          }),
      ],
      'targets': [
        for (final target in document.targets)
          _extend(previousTargets[target.id], {
            'id': target.id,
            'fingerprint': target.identity.videoFingerprint,
            'revision': target.identity.targetRevision,
            'anchorUs': target.anchorTime.inMicroseconds,
            'region': target.region.toCoordinates(),
            'viewport': target.viewport.toCoordinates(),
            'samples': target.path?.samples
                .map(
                  (sample) => {
                    'timeUs': sample.presentationTime.inMicroseconds,
                    'status': sample.status.name,
                    'origin': sample.origin.name,
                    'transform': sample.transform == null
                        ? null
                        : [
                            sample.transform!.a,
                            sample.transform!.b,
                            sample.transform!.tx,
                            sample.transform!.c,
                            sample.transform!.d,
                            sample.transform!.ty,
                          ],
                  },
                )
                .toList(),
          }),
      ],
      'audio': [
        for (final audio in document.audio)
          _extend(previousAudio[audio.id], {
            'id': audio.id,
            'clip': audio.clip.toJson(),
            'startUs': audio.start.inMicroseconds,
            'sourceDurationUs': audio.sourceDuration.inMicroseconds,
          }),
      ],
    };
  }

  VideoDocumentFile fromJson(Object? value) {
    final root = _map(value);
    if (root['format'] != format ||
        root['version'] is! int ||
        root['version'] != version) {
      throw const FormatException(
        'Unsupported video document format or version.',
      );
    }
    final rawSource = _map(root['source']);
    final source = VideoSource(
      path: _string(rawSource['path']),
      fingerprint: _string(rawSource['fingerprint']),
      width: _int(rawSource['width']),
      height: _int(rawSource['height']),
      duration: _time(rawSource['durationUs']),
      firstPresentationTime: _time(rawSource['originUs']),
      hasAudio: _bool(rawSource['hasAudio']),
      frameTimes: _list(rawSource['frameTimesUs']).map(_time),
      frameTicks: rawSource['frameTicks'] == null
          ? null
          : _list(rawSource['frameTicks']).map((ticks) {
              final pair = _list(ticks);
              if (pair.length != 2) {
                throw const FormatException('Invalid media timestamp.');
              }
              return SourceFrameTime(_int(pair[0]), _int(pair[1]));
            }),
    );
    final annotations = _list(root['annotations']).map((raw) {
      final item = _map(raw), timing = _map(item['timing']);
      final graphic = Graphic.fromJson(_map(item['graphic']));
      if (graphic.id != _string(item['id'])) {
        throw const FormatException('Graphic identity mismatch.');
      }
      final targetId = item['targetId'];
      return VideoAnnotation(
        graphic: graphic,
        targetId: targetId == null ? null : _string(targetId),
        timing: AnnotationTiming(
          start: _time(timing['startUs']),
          drawDuration: _time(timing['drawUs']),
          hold: timing['holdUs'] == null ? null : _time(timing['holdUs']),
          exitDuration: _time(timing['exitUs']),
        ),
        exitMotion: _enum(ExitMotion.values, item['exitMotion']),
        exitDirection: _enum(ExitDirection.values, item['exitDirection']),
      );
    });
    final targets = _list(root['targets']).map((raw) {
      final item = _map(raw);
      final identity = TrackingIdentity(
        videoFingerprint: _string(item['fingerprint']),
        targetId: _string(item['id']),
        targetRevision: _int(item['revision']),
      );
      final samples = item['samples'];
      return VideoTrackingTarget(
        identity: identity,
        anchorTime: _time(item['anchorUs']),
        region: _region(item['region']),
        viewport: _region(item['viewport']),
        path: samples == null
            ? null
            : TrackingPath(
                identity: identity,
                samples: _list(samples).map((rawSample) {
                  final sample = _map(rawSample);
                  final rawMatrix = sample['transform'];
                  FrameTransform? matrix;
                  if (rawMatrix != null) {
                    final numbers = _list(rawMatrix).map(_double).toList();
                    if (numbers.length != 6) {
                      throw const FormatException(
                        'Invalid tracking transform.',
                      );
                    }
                    matrix = FrameTransform(
                      numbers[0],
                      numbers[1],
                      numbers[2],
                      numbers[3],
                      numbers[4],
                      numbers[5],
                    );
                  }
                  return TrackingSample(
                    presentationTime: _time(sample['timeUs']),
                    status: _enum(TrackingStatus.values, sample['status']),
                    transform: matrix,
                    origin: _enum(
                      TrackingSampleOrigin.values,
                      sample['origin'],
                    ),
                  );
                }),
              ),
      );
    });
    final audio = _list(root['audio']).map((raw) {
      final item = _map(raw), clip = _map(item['clip']);
      // Validate required wire types before the shared legacy decoder applies
      // compatibility defaults. A corrupt new file must not silently change gain.
      _string(clip['name']);
      _string(clip['data']);
      _double(clip['trimStart']);
      _double(clip['trimEnd']);
      _double(clip['volume']);
      _bool(clip['drawingOnly']);
      return VideoAudioPlacement(
        id: _string(item['id']),
        clip: AudioClip.fromJson(clip),
        start: _time(item['startUs']),
        sourceDuration: _time(item['sourceDurationUs']),
      );
    });
    return VideoDocumentFile(
      VideoAnnotationDocument(
        id: _string(root['id']),
        title: _string(root['title']),
        source: source,
        annotations: annotations,
        targets: targets,
        audio: audio,
        drawingSettings: ProjectSettings.fromJson(_map(root['settings'])),
        originalAudioVolume: _double(root['originalAudioVolume']),
      ),
      original: root,
    );
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Expected an object.');
    }
    return value;
  }

  static List<dynamic> _list(Object? value) {
    if (value is! List) throw const FormatException('Expected an array.');
    return value;
  }

  static String _string(Object? value) {
    if (value is! String) throw const FormatException('Expected text.');
    return value;
  }

  static int _int(Object? value) {
    if (value is! int) throw const FormatException('Expected an integer.');
    return value;
  }

  static double _double(Object? value) {
    if (value is! num || !value.isFinite) {
      throw const FormatException('Expected a finite number.');
    }
    return value.toDouble();
  }

  static bool _bool(Object? value) {
    if (value is! bool) throw const FormatException('Expected a boolean.');
    return value;
  }

  static Duration _time(Object? value) => Duration(microseconds: _int(value));
  static T _enum<T extends Enum>(List<T> values, Object? name) {
    final match = values.where((value) => value.name == name).firstOrNull;
    if (match == null) throw const FormatException('Unknown behavior.');
    return match;
  }

  static TrackingRegion _region(Object? value) {
    final numbers = _list(value).map(_int).toList();
    if (numbers.length != 4) {
      throw const FormatException('Invalid tracking region.');
    }
    return TrackingRegion(numbers[0], numbers[1], numbers[2], numbers[3]);
  }

  static Map<String, Map> _index(Object? items) => {
    if (items is List)
      for (final item in items.whereType<Map>())
        if (item['id'] is String) item['id'] as String: item,
  };
  static Map<String, dynamic> _extend(
    Object? previous,
    Map<String, dynamic> fields,
  ) => {
    if (previous is Map) ...Map<String, dynamic>.from(previous),
    for (final entry in fields.entries)
      entry.key: entry.value is Map<String, dynamic>
          ? _extend(
              previous is Map ? previous[entry.key] : null,
              entry.value as Map<String, dynamic>,
            )
          : entry.value,
  };
}

part of 'export_verification.dart';

/// One full decode plus a fresh mix of the original voice sources. Keep
/// scratch data local and never expose arbitrary paths or filter strings.
class _Decode {
  _Decode(this.root, this.video);
  final Directory root;
  final String video;
  bool hasVideo = false, hasAudio = false;
  File get frames => File('${root.path}/luma.raw');
  File get output => File('${root.path}/output.pcm');
  File get source => File('${root.path}/source.pcm');
  static const test = bool.fromEnvironment('NATIVE_EXPORT_TEST');

  Future<List> _streams() async {
    final args = [
      '-v',
      'error',
      '-show_entries',
      'stream=codec_type,width,height,duration,start_time',
      '-of',
      'json',
      '-f',
      'mov',
      video,
    ];
    final String data;
    if (test) {
      final result = await Process.run('ffprobe', args);
      if (result.exitCode != 0) throw const _InvalidMedia();
      data = result.stdout as String;
    } else {
      final session = await FFprobeKit.executeWithArguments(args);
      if (!ReturnCode.isSuccess(await session.getReturnCode())) {
        throw const _InvalidMedia();
      }
      data = await session.getOutput() ?? '';
    }
    return jsonDecode(data)['streams'] as List;
  }

  Future<void> read(
    _Report report,
    List<AudioRegion> regions,
    bool Function() current,
  ) async {
    final streams = await _streams();
    final stream = streams.where((s) => s['codec_type'] == 'video').firstOrNull;
    if (stream == null) {
      report.warn('missingVideoTrack');
      return;
    }
    hasVideo = true;
    final settings = report.plan.project.settings;
    if (stream['width'] != settings.outputSize.width.round() ||
        stream['height'] != settings.outputSize.height.round()) {
      report.warn('resolutionMismatch');
    }
    final duration = report.duration = double.tryParse('${stream['duration']}');
    if (duration == null ||
        (duration * report.fps - report.expected).abs() > .5) {
      report.warn('durationMismatch');
    }
    final audio = streams.where((s) => s['codec_type'] == 'audio').firstOrNull;
    hasAudio = audio != null;
    if (!hasAudio && regions.isNotEmpty) report.warn('missingAudio');
    final compare = hasAudio && regions.isNotEmpty;
    if (compare) {
      report.checkStarts(audio['start_time'], stream['start_time']);
    }
    final args = [
      '-nostdin',
      '-v',
      'error',
      '-xerror',
      '-f',
      'mov',
      '-i',
      video,
    ];
    if (compare) {
      for (final (i, region) in regions.indexed) {
        if (!current()) throw const _Stale();
        final input = File('${root.path}/$i.bin');
        await input.writeAsBytes(base64Decode(region.clip.data));
        args.addAll([
          '-protocol_whitelist',
          'file',
          '-format_whitelist',
          'wav,mp3,mov,mp4,m4a,3gp,3g2,mj2,aac,ogg,flac,aiff',
          '-i',
          input.path,
        ]);
      }
      args.addAll(['-filter_complex', audioMixFilter(regions)]);
    }
    final limit = '${report.expected / report.fps + 1}';
    args.addAll([
      '-map',
      '0:v:0',
      '-vf',
      'scale=$_width:$_height:flags=area,format=gray',
      '-vsync',
      '0',
      '-t',
      limit,
      '-f',
      'rawvideo',
      frames.path,
    ]);
    if (compare) {
      void pcm(String map, File target) => args.addAll([
        '-map',
        map,
        '-ac',
        '1',
        '-ar',
        '$_rate',
        '-t',
        limit,
        '-f',
        's16le',
        target.path,
      ]);
      pcm('0:a:0', output);
      pcm('[aout]', source);
    }
    if (!current()) throw const _Stale();
    if (test) {
      if ((await Process.run('ffmpeg', args)).exitCode != 0) {
        throw const _InvalidMedia();
      }
    } else {
      final job = await FFmpegKit.executeWithArguments(args);
      if (!ReturnCode.isSuccess(await job.getReturnCode())) {
        throw const _InvalidMedia();
      }
    }
  }
}

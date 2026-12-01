import 'flutter_demo_artwork.dart';

import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/document/domain/project.dart';

/// Polished starter compositions for the default 960×540 board. Every visual
/// remains an ordinary editable Graphic after insertion.
class BuiltInTemplates {
  static const flutterDash = 'Flutter + Dash';
  static const dartAsyncGenerators = 'Dart Learning: Async Generators';

  static const names = [
    flutterDash,
    'Character Speaking',
    'Character Thinking',
    'Character with Caption',
    'Title Intro',
    dartAsyncGenerators,
  ];

  static Future<Scene> load(String name) async {
    if (!names.contains(name)) throw ArgumentError.value(name, 'name');
    if (name == flutterDash) return createFlutterDashScene();
    final isDartLesson = name == dartAsyncGenerators;
    final characters = isDartLesson
        ? const <String>[]
        : await Future.wait([
            for (final file in ['peep-102.svg', 'peep-64.svg', 'peep-43.svg'])
              rootBundle.loadString('assets/library/$file'),
          ]);

    Graphic drawing(
      String source,
      String label,
      double x,
      double y,
      double width,
      double height, {
      double delay = .08,
      double duration = 1,
    }) => Graphic(
      name: label,
      svg: source,
      x: x,
      y: y,
      width: width,
      height: height,
      delay: delay,
      duration: duration,
    );

    Graphic text(
      String value,
      double x,
      double y,
      double width,
      double height, {
      double size = 28,
      int color = 0xff141820,
      bool bold = false,
      double delay = .08,
      double duration = .65,
    }) => Graphic(
      name: value,
      text: value,
      font: 'Noto Sans',
      fontSize: size,
      bold: bold,
      color: color,
      x: x,
      y: y,
      width: width,
      height: height,
      delay: delay,
      duration: duration,
    );

    String svg(double width, double height, String body) =>
        '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" viewBox="0 0 $width $height">$body</svg>';
    final speech = svg(
      500,
      190,
      '<path d="M28 8h444a20 20 0 0 1 20 20v105a20 20 0 0 1-20 20H150l-55 29 13-29H28a20 20 0 0 1-20-20V28A20 20 0 0 1 28 8Z" fill="white" stroke="#141820" stroke-width="7" stroke-linejoin="round"/>',
    );
    final thought = svg(
      500,
      205,
      '<rect x="7" y="7" width="466" height="151" rx="28" fill="white" stroke="#141820" stroke-width="7"/><circle cx="408" cy="181" r="14" fill="white" stroke="#141820" stroke-width="6"/><circle cx="449" cy="197" r="7" fill="#246bfd"/>',
    );
    final accentLine = svg(
      330,
      16,
      '<path d="M4 8h322" stroke="#246bfd" stroke-width="8" stroke-linecap="round"/>',
    );
    final spark = svg(
      110,
      110,
      '<circle cx="55" cy="55" r="43" fill="none" stroke="#246bfd" stroke-width="7"/><path d="M55 28v54M28 55h54" stroke="#141820" stroke-width="7" stroke-linecap="round"/><path d="M83 18l14-10M94 31l12-2" stroke="#f4b400" stroke-width="6" stroke-linecap="round"/>',
    );
    final asyncBadge = svg(
      250,
      40,
      '<rect x="2" y="2" width="246" height="36" rx="18" fill="#e8f7ff" stroke="#8bd9f7" stroke-width="2"/><circle cx="22" cy="20" r="7" fill="#13b9fd"/>',
    );
    final generatorLoop = svg(
      250,
      132,
      '<rect x="4" y="4" width="242" height="124" rx="22" fill="#f7f9fc" stroke="#dce4ef" stroke-width="4"/><path d="M52 66h118" stroke="#246bfd" stroke-width="7" stroke-linecap="round"/><path d="m157 49 20 17-20 17" fill="none" stroke="#246bfd" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="48" cy="66" r="17" fill="#54c5f8"/><circle cx="202" cy="66" r="17" fill="#1254b8"/><path d="M202 45c31-30 42 45 4 42" fill="none" stroke="#f4b400" stroke-width="5" stroke-linecap="round"/>',
    );
    final transformCard = svg(
      360,
      158,
      '<rect x="4" y="4" width="352" height="150" rx="22" fill="#0e2442" stroke="#1f4d80" stroke-width="4"/><path d="M179 36v86" stroke="#56708f" stroke-width="2"/><path d="M144 79h69" stroke="#54c5f8" stroke-width="6" stroke-linecap="round"/><path d="m202 67 14 12-14 12" fill="none" stroke="#54c5f8" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>',
    );
    final apiStream = svg(
      520,
      120,
      '<rect x="4" y="4" width="512" height="112" rx="22" fill="#f7f9fc" stroke="#dce4ef" stroke-width="4"/><path d="M78 61h90M225 61h85M367 61h74" stroke="#7c8ba1" stroke-width="5" stroke-linecap="round" stroke-dasharray="10 9"/><circle cx="56" cy="61" r="24" fill="#e8f7ff" stroke="#13b9fd" stroke-width="5"/><path d="M45 64c8-22 23-22 29 0M47 68h25" fill="none" stroke="#1254b8" stroke-width="4" stroke-linecap="round"/><rect x="170" y="35" width="54" height="52" rx="10" fill="#246bfd"/><path d="M184 50h26M184 61h20M184 72h26" stroke="white" stroke-width="4" stroke-linecap="round"/><circle cx="338" cy="61" r="24" fill="#fff3cc" stroke="#f4b400" stroke-width="5"/><path d="M329 62h18M338 53v18" stroke="#141820" stroke-width="4" stroke-linecap="round"/><rect x="443" y="36" width="50" height="50" rx="12" fill="#eaf2ff" stroke="#246bfd" stroke-width="5"/>',
    );
    final streamWave = svg(
      360,
      48,
      '<path d="M4 24h352" stroke="#dce4ef" stroke-width="5" stroke-linecap="round"/><circle cx="44" cy="24" r="12" fill="#54c5f8"/><circle cx="132" cy="24" r="12" fill="#246bfd"/><circle cx="220" cy="24" r="12" fill="#1254b8"/><circle cx="308" cy="24" r="12" fill="#f4b400"/>',
    );
    final narration = switch (name) {
      dartAsyncGenerators => await rootBundle.load(
        'assets/sounds/dart-async-generators-narration.m4a',
      ),
      _ => null,
    };
    final narrationName = switch (name) {
      dartAsyncGenerators => 'dart-async-generators-narration.m4a',
      _ => null,
    };

    return Scene(
      name: name,
      voiceover: narration == null
          ? null
          : AudioClip(
              name: narrationName!,
              data: base64Encode(
                narration.buffer.asUint8List(
                  narration.offsetInBytes,
                  narration.lengthInBytes,
                ),
              ),
              volume: 1,
            ),
      cameras: isDartLesson
          ? [
              CameraMove(
                start: 0,
                end: 12.5,
                fromX: 480,
                fromY: 270,
                fromZoom: 1,
                toZoom: 1.025,
                toX: 480,
                toY: 270,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 12.5,
                end: 30,
                fromX: 480,
                fromY: 270,
                toX: 480,
                toY: 270,
                fromZoom: 1.025,
                toZoom: 1.015,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 35.8,
                end: 56,
                toX: 480,
                toY: 270,
                fromX: 480,
                fromY: 270,
                fromZoom: 1.015,
                toZoom: 1.025,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 57,
                end: 64.8,
                fromX: 480,
                fromY: 270,
                toX: 480,
                toY: 270,
                fromZoom: 1.025,
                toZoom: 1,
                ease: CameraEase.easeInOut,
              ),
            ]
          : const [],
      graphics: switch (name) {
        'Character Speaking' => [
          drawing(
            characters[0],
            'Presenter',
            72,
            142,
            245,
            331,
            delay: 0,
            duration: 1.25,
          ),
          drawing(speech, 'Speech card', 330, 55, 555, 211, duration: .9),
          text(
            'Make every idea easy to understand.',
            405,
            103,
            410,
            58,
            size: 32,
            bold: true,
            duration: .8,
          ),
          text(
            'Draw it. Explain it. Share it.',
            405,
            174,
            325,
            36,
            size: 20,
            color: 0xff536174,
            duration: .55,
          ),
          drawing(accentLine, 'Accent', 410, 308, 330, 16, duration: .4),
          text(
            'MBSketch',
            410,
            350,
            210,
            45,
            size: 26,
            color: 0xff246bfd,
            bold: true,
            duration: .55,
          ),
        ],
        'Character Thinking' => [
          drawing(
            thought,
            'Thought card',
            74,
            48,
            510,
            209,
            delay: 0,
            duration: .9,
          ),
          text(
            'كل فكرة عظيمة تبدأ بخط.',
            142,
            100,
            365,
            58,
            size: 34,
            bold: true,
            duration: .85,
          ),
          text(
            'فكّر، ارسم، واحكِ قصتك.',
            195,
            170,
            270,
            38,
            size: 21,
            color: 0xff536174,
            duration: .55,
          ),
          drawing(
            characters[1],
            'Thinking character',
            637,
            155,
            230,
            311,
            duration: 1.2,
          ),
          drawing(accentLine, 'Accent', 168, 315, 330, 16, duration: .4),
          text(
            'مساحتك للأفكار البصرية',
            164,
            354,
            330,
            46,
            size: 25,
            color: 0xff246bfd,
            bold: true,
            duration: .65,
          ),
        ],
        'Character with Caption' => [
          drawing(
            characters[2],
            'Story character',
            74,
            115,
            260,
            351,
            delay: 0,
            duration: 1.25,
          ),
          drawing(
            svg(
              12,
              300,
              '<rect width="12" height="300" rx="6" fill="#246bfd"/>',
            ),
            'Accent bar',
            392,
            104,
            12,
            300,
            duration: .4,
          ),
          text(
            'EXPLAIN IT CLEARLY',
            452,
            112,
            270,
            30,
            size: 17,
            color: 0xff246bfd,
            bold: true,
            duration: .45,
          ),
          text(
            'Turn complex ideas\ninto simple stories.',
            452,
            170,
            395,
            120,
            size: 38,
            bold: true,
            duration: 1,
          ),
          text(
            'A ready-to-edit scene for lessons,\nproduct demos and social video.',
            452,
            315,
            375,
            78,
            size: 20,
            color: 0xff536174,
            duration: .75,
          ),
        ],
        'Title Intro' => [
          drawing(
            spark,
            'MBSketch mark',
            425,
            54,
            110,
            110,
            delay: 0,
            duration: .8,
          ),
          text(
            'Turn ideas into motion',
            212,
            192,
            536,
            70,
            size: 48,
            bold: true,
            duration: 1,
          ),
          text(
            'حوّل أفكارك إلى قصة مرسومة',
            260,
            284,
            440,
            54,
            size: 29,
            color: 0xff246bfd,
            bold: true,
            duration: .8,
          ),
          drawing(accentLine, 'Accent', 315, 372, 330, 16, duration: .4),
          text(
            'DRAW  •  EXPLAIN  •  SHARE',
            324,
            417,
            312,
            32,
            size: 18,
            color: 0xff536174,
            bold: true,
            duration: .55,
          ),
        ],
        dartAsyncGenerators => [
          drawing(
            asyncBadge,
            'Dart lesson badge',
            58,
            35,
            250,
            40,
            delay: 0,
            duration: .5,
          ),
          text(
            'DART VISUAL LESSON',
            90,
            45,
            195,
            22,
            size: 16,
            color: 0xff1254b8,
            bold: true,
            delay: .08,
            duration: .65,
          ),
          text(
            'Async generators, made visual',
            58,
            96,
            650,
            58,
            size: 43,
            bold: true,
            delay: .15,
            duration: 1.1,
          ),
          text(
            'Yield values over time without holding everything in memory.',
            60,
            160,
            610,
            34,
            size: 21,
            color: 0xff536174,
            delay: .2,
            duration: 1,
          ),
          drawing(
            generatorLoop,
            'Generator flow',
            58,
            220,
            250,
            132,
            delay: .5,
            duration: 3.4,
          ),
          text(
            'GENERATOR',
            85,
            242,
            115,
            24,
            size: 16,
            color: 0xff246bfd,
            bold: true,
            delay: .25,
            duration: 1.4,
          ),
          text(
            'yield',
            164,
            274,
            62,
            24,
            size: 18,
            color: 0xff1254b8,
            bold: true,
            delay: .25,
            duration: 1.4,
          ),
          text(
            'One value at a time',
            83,
            365,
            210,
            28,
            size: 20,
            bold: true,
            delay: .55,
            duration: 2,
          ),
          text(
            'Less memory  •  Work on demand',
            60,
            405,
            270,
            25,
            size: 16,
            color: 0xff536174,
            delay: .45,
            duration: 2.1,
          ),
          drawing(
            transformCard,
            'Sync to async transformation',
            360,
            220,
            360,
            158,
            delay: 1,
            duration: 4,
          ),
          text(
            'sync*',
            398,
            253,
            100,
            31,
            size: 26,
            color: 0xffffffff,
            bold: true,
            delay: .25,
            duration: 1.6,
          ),
          text(
            'async*',
            587,
            253,
            110,
            31,
            size: 26,
            color: 0xff54c5f8,
            bold: true,
            delay: .25,
            duration: 1.8,
          ),
          text(
            'Iterable',
            397,
            319,
            105,
            28,
            size: 20,
            color: 0xffb8c8db,
            delay: .4,
            duration: 2,
          ),
          text(
            'Stream',
            595,
            319,
            100,
            28,
            size: 20,
            color: 0xffffffff,
            bold: true,
            delay: .35,
            duration: 2,
          ),
          text(
            'Await Futures, then yield only changed values.',
            375,
            392,
            345,
            30,
            size: 16,
            color: 0xff536174,
            delay: .7,
            duration: 3.4,
          ),
          text(
            'POLL  •  COMPARE  •  YIELD',
            60,
            447,
            250,
            24,
            size: 16,
            color: 0xff246bfd,
            bold: true,
            delay: 1.2,
            duration: 2.2,
          ),
          drawing(
            apiStream,
            'API polling stream',
            350,
            425,
            520,
            105,
            delay: .6,
            duration: 6.8,
          ),
          drawing(
            streamWave,
            'Stream values',
            58,
            501,
            270,
            29,
            delay: .7,
            duration: 5.5,
          ),
          text(
            'Listen as each update arrives',
            60,
            477,
            260,
            21,
            size: 15,
            color: 0xff536174,
            bold: true,
            delay: .6,
            duration: 4.5,
          ),
        ],
        _ => const [],
      },
    );
  }

  /// Optional project-level writing ambience for templates designed with
  /// sound. Existing project music must remain untouched by the caller.
  static Future<AudioClip?> suggestedMusic(String name) async {
    if (name != dartAsyncGenerators) return null;
    final bytes = await rootBundle.load('assets/sounds/writing_pencil.wav');
    return AudioClip(
      name: 'writing_pencil.wav',
      data: base64Encode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
      volume: .22,
      drawingOnly: true,
    );
  }

  static DoodleProject applySuggestedMusic(
    DoodleProject project,
    AudioClip? suggested,
  ) {
    if (suggested == null) return project;
    final current = project.music;
    final legacyFlutterAmbience =
        current?.name == 'writing_soft.wav' &&
        current?.drawingOnly == true &&
        ((current?.volume ?? 0) - .14).abs() < 1e-9;
    if (current != null && !legacyFlutterAmbience) return project;
    return project.copyWith(music: suggested);
  }
}
